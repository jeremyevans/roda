require_relative "../spec_helper"

describe 'response.cache_control' do
  it 'sets the Cache-Control header' do
    app(:caching) do |r|
      response.cache_control :public=>true, :no_cache=>true, :max_age => 60
    end
    header(RodaResponseHeaders::CACHE_CONTROL).split(', ').sort.must_equal ['max-age=60', 'no-cache', 'public']
  end

  it 'does not add a Cache-Control header if it would be empty' do
    app(:caching) do |r|
      response.cache_control({})
    end
    header(RodaResponseHeaders::CACHE_CONTROL).must_be_nil
  end

  it 'skips Cache-Control nil parameters' do
    app(:caching) do |r|
      response.cache_control(:max_age=>nil)
    end
    header(RodaResponseHeaders::CACHE_CONTROL).must_be_nil
  end
end

describe 'response.expires' do
  it 'sets the Cache-Control and Expires header' do
    app(:caching) do |r|
      response.expires 60, :public=>true, :no_cache=>true
    end
    header(RodaResponseHeaders::CACHE_CONTROL).split(', ').sort.must_equal ['max-age=60', 'no-cache', 'public']
    ((Time.httpdate(header(RodaResponseHeaders::EXPIRES)) - Time.now).round - 60).abs.must_be :<=, 1
  end

  it 'can be called with only one argument' do
    app(:caching) do |r|
      response.expires 60
    end
    header(RodaResponseHeaders::CACHE_CONTROL).split(', ').sort.must_equal ['max-age=60']
    ((Time.httpdate(header(RodaResponseHeaders::EXPIRES)) - Time.now).round - 60).abs.must_be :<=, 1
  end
end

describe 'response.finish' do
  it 'removes Content-Type and Content-Length for 304 responses' do
    app(:caching) do |r|
      response.status = 304
      nil
    end
    header(RodaResponseHeaders::CONTENT_TYPE).must_be_nil
    header(RodaResponseHeaders::CONTENT_LENGTH).must_be_nil
  end

  it 'does not change non-304 responses' do
    app(:caching) do |r|
      response.status = 200
      nil
    end
    header(RodaResponseHeaders::CONTENT_TYPE).must_equal 'text/html'
    header(RodaResponseHeaders::CONTENT_LENGTH).must_equal '0'
  end
end

describe 'request.last_modified' do
  it 'ignores nil' do
    app(:caching) do |r|
      r.last_modified nil
    end
    header(RodaResponseHeaders::LAST_MODIFIED).must_be_nil
  end

  it 'does not change a status other than 200' do
    app(:caching) do |r|
      response.status = 201
      r.last_modified Time.now
    end
    status.must_equal 201
    status('HTTP_IF_MODIFIED_SINCE' => 'Sun, 26 Sep 2030 23:43:52 GMT').must_equal 201
    status('HTTP_IF_MODIFIED_SINCE' => 'Sun, 26 Sep 2000 23:43:52 GMT').must_equal 201
  end
end

describe 'request.last_modified' do
  def res(a={})
    s, h, b = req(a)
    h[RodaResponseHeaders::LAST_MODIFIED].must_equal @last_modified.httpdate
    [s, b.join]
  end

  before(:all) do
    lm = @last_modified = Time.now
    app(:caching) do |r|
      r.last_modified lm
      'ok'
    end
  end

  it 'just sets Last-Modified if no If-Modified-Since header' do
    res.must_equal [200, 'ok']
  end

  it 'just sets Last-Modified if bogus If-Modified-Since header' do
    res('HTTP_IF_MODIFIED_SINCE' => 'a really weird date').must_equal [200, 'ok']
  end

  it 'just sets Last-Modified if modified since If-Modified-Since header' do
    res('HTTP_IF_MODIFIED_SINCE' => (@last_modified - 1).httpdate).must_equal [200, 'ok']
  end

  it 'sets Last-Modified and returns 304 if modified on If-Modified-Since header' do
    res('HTTP_IF_MODIFIED_SINCE' => @last_modified.httpdate).must_equal [304, '']
  end

  it 'sets Last-Modified and returns 304 if modified before If-Modified-Since header' do
    res('HTTP_IF_MODIFIED_SINCE' => (@last_modified + 1).httpdate).must_equal [304, '']
  end

  it 'returns 304 for HEAD requests if modified before If-Modified-Since header' do
    res('REQUEST_METHOD' => 'HEAD', 'HTTP_IF_MODIFIED_SINCE' => (@last_modified + 1).httpdate).must_equal [304, '']
  end

  it 'ignores If-Modified-Since header for methods other than GET and HEAD' do
    res('REQUEST_METHOD' => 'POST', 'HTTP_IF_MODIFIED_SINCE' => (@last_modified + 1).httpdate).must_equal [200, 'ok']
    res('REQUEST_METHOD' => 'PUT', 'HTTP_IF_MODIFIED_SINCE' => @last_modified.httpdate).must_equal [200, 'ok']
  end

  it 'sets Last-Modified if If-None-Match header present' do
    res('HTTP_IF_NONE_MATCH' => '*', 'HTTP_IF_MODIFIED_SINCE' => (@last_modified + 1).httpdate).must_equal [200, 'ok']
  end

  it 'sets Last-Modified if modified before If-Unmodified-Since header' do
    res('HTTP_IF_UNMODIFIED_SINCE' => (@last_modified + 1).httpdate).must_equal [200, 'ok']
  end

  it 'sets Last-Modified if modified on If-Unmodified-Since header' do
    res('HTTP_IF_UNMODIFIED_SINCE' => @last_modified.httpdate).must_equal [200, 'ok']
  end

  it 'sets Last-Modified and returns 412 if modified after If-Unmodified-Since header' do
    res('HTTP_IF_UNMODIFIED_SINCE' => (@last_modified - 1).httpdate).must_equal [412, '']
    res('HTTP_IF_UNMODIFIED_SINCE' => (@last_modified - 1).httpdate, 'HTTP_IF_NONE_MATCH' => '*').must_equal [412, '']
    res('HTTP_IF_UNMODIFIED_SINCE' => (@last_modified - 1).httpdate, 'HTTP_IF_MODIFIED_SINCE' => (@last_modified + 1).httpdate).must_equal [412, '']
  end
end

describe 'request.etag' do
  before(:all) do
    app(:caching) do |r|
      r.is "pos" do
        r.etag('foo', {weak: true})
        'ok'
      end
      r.is "extra_kw" do
        r.etag('foo', bad: true)
        'ok'
      end
      r.is "" do
        response.status = r.env['status'].to_i if r.env['status']
        etag_opts = {}
        etag_opts[:new_resource] = r.env['new_resource'] == 'true' if r.env.has_key?('new_resource')
        etag_opts[:weak] = r.env['weak'] == 'true' if r.env.has_key?('weak')
        r.etag 'foo', **etag_opts
        'ok'
      end
    end
  end

  def res(a={})
    a['status'] = a['status'].to_s if a['status']
    s, h, b = req(a)
    h[RodaResponseHeaders::ETAG].must_equal '"foo"'
    [s, b.join]
  end

  it 'uses a weak etag with the :weak option' do
    header(RodaResponseHeaders::ETAG, 'weak'=>'true').must_equal 'W/"foo"'
  end

  deprecated "warns for positional hash usage and unexpected keywords" do
    body('/pos').must_equal 'ok'
    body('/extra_kw').must_equal 'ok'
  end

  describe 'for GET requests' do
    it "sets etag if no If-None-Match" do
      res.must_equal [200, 'ok']
    end

    it "sets etag and returns 304 if If-None-Match is *" do
      res('HTTP_IF_NONE_MATCH' => '*').must_equal [304, '']
    end

    it "sets etag and if If-None-Match is * and it is a new resource" do
      res('HTTP_IF_NONE_MATCH' => '*', 'new_resource'=>'true').must_equal [200, 'ok']
    end

    it "sets etag and returns 304 if If-None-Match is etag" do
      res('HTTP_IF_NONE_MATCH' => '"foo"').must_equal [304, '']
    end

    it "sets etag and returns 304 if If-None-Match includes etag" do
      res('HTTP_IF_NONE_MATCH' => '"bar", "foo"').must_equal [304, '']
    end

    it "sets etag and returns 304 if If-None-Match includes the weak form of the etag" do
      res('HTTP_IF_NONE_MATCH' => 'W/"foo"').must_equal [304, '']
      res('HTTP_IF_NONE_MATCH' => '"bar", W/"foo"').must_equal [304, '']
    end

    it "returns 304 if If-None-Match includes the strong form of a weak etag" do
      status('HTTP_IF_NONE_MATCH' => '"foo"', 'weak'=>'true').must_equal 304
      status('HTTP_IF_NONE_MATCH' => 'W/"bar", "foo"', 'weak'=>'true').must_equal 304
      status('HTTP_IF_NONE_MATCH' => 'W/"bar"', 'weak'=>'true').must_equal 200
    end

    it "sets etag if If-None-Match does not include etag" do
      res('HTTP_IF_NONE_MATCH' => '"bar", "baz"').must_equal [200, 'ok']
    end

    it "sets etag and does not change status code if status code set and not 2xx or 304 if If-None-Match is etag" do
      res('HTTP_IF_NONE_MATCH' => '"foo"', 'status'=>499).must_equal [499, 'ok']
    end

    it "sets etag and returns 304 if status code set to 2xx if If-None-Match is etag" do
      res('HTTP_IF_NONE_MATCH' => '"foo"', 'status'=>201).must_equal [304, '']
    end

    it "sets etag and returns 304 if status code is already 304 if If-None-Match is etag" do
      res('HTTP_IF_NONE_MATCH' => '"foo"', 'status'=>304).must_equal [304, '']
    end

    it "sets etag if If-Match is *" do
      res('HTTP_IF_MATCH' => '*').must_equal [200, 'ok']
    end

    it "sets etag if If-Match is etag" do
      res('HTTP_IF_MATCH' => '"foo"').must_equal [200, 'ok']
    end

    it "sets etag if If-Match includes etag" do
      res('HTTP_IF_MATCH' => '"bar", "foo"').must_equal [200, 'ok']
    end

    it "sets etag and returns 412 if If-Match is given a weak etag" do
      status('HTTP_IF_MATCH' => 'W/"foo"', 'weak'=>'true').must_equal 412
    end

    it "sets etag if If-Match is * and etag is weak" do
      status('HTTP_IF_MATCH' => '*', 'weak'=>'true').must_equal 200
    end

    it "sets etag and returns 412 if If-Match is * for new resources and etag is weak" do
      status('HTTP_IF_MATCH' => '*', 'weak'=>'true', 'new_resource'=>'true').must_equal 412
    end

    it "sets etag and returns 412 if If-Match is * for new resources" do
      res('HTTP_IF_MATCH' => '*', 'new_resource'=>'true').must_equal [412, '']
    end

    it "sets etag if If-Match does not include etag" do
      res('HTTP_IF_MATCH' => '"bar", "baz"', 'new_resource'=>'true').must_equal [412, '']
    end
  end

  describe 'for PUT requests' do
    def res(a={})
      super(a.merge('REQUEST_METHOD'=>'PUT'))
    end

    it "sets etag if no If-None-Match" do
      res.must_equal [200, 'ok']
    end

    it "sets etag and returns 412 if If-None-Match is *" do
      res('HTTP_IF_NONE_MATCH' => '*').must_equal [412, '']
    end

    it "sets etag and if If-None-Match is * and it is a new resource" do
      res('HTTP_IF_NONE_MATCH' => '*', 'new_resource'=>'true').must_equal [200, 'ok']
    end

    it "sets etag and returns 412 if If-None-Match is etag" do
      res('HTTP_IF_NONE_MATCH' => '"foo"').must_equal [412, '']
    end

    it "sets etag and returns 412 if If-None-Match includes etag" do
      res('HTTP_IF_NONE_MATCH' => '"bar", "foo"').must_equal [412, '']
    end

    it "sets etag if If-None-Match does not include etag" do
      res('HTTP_IF_NONE_MATCH' => '"bar", "baz"').must_equal [200, 'ok']
    end

    it "sets etag and does not change status code if status code set and not 2xx or 304 if If-None-Match is etag" do
      res('HTTP_IF_NONE_MATCH' => '"foo"', 'status'=>499).must_equal [499, 'ok']
    end

    it "sets etag and returns 304 if status code set to 2xx if If-None-Match is etag" do
      res('HTTP_IF_NONE_MATCH' => '"foo"', 'status'=>201).must_equal [412, '']
    end

    it "sets etag and returns 304 if status code is already 304 if If-None-Match is etag" do
      res('HTTP_IF_NONE_MATCH' => '"foo"', 'status'=>304).must_equal [412, '']
    end

    it "sets etag if If-Match is *" do
      res('HTTP_IF_MATCH' => '*').must_equal [200, 'ok']
    end

    it "sets etag if If-Match is etag" do
      res('HTTP_IF_MATCH' => '"foo"').must_equal [200, 'ok']
    end

    it "sets etag if If-Match includes etag" do
      res('HTTP_IF_MATCH' => '"bar", "foo"').must_equal [200, 'ok']
    end

    it "sets etag and returns 412 if If-Match is * for new resources" do
      res('HTTP_IF_MATCH' => '*', 'new_resource'=>'true').must_equal [412, '']
    end

    it "sets etag if If-Match does not include etag" do
      res('HTTP_IF_MATCH' => '"bar", "baz"', 'new_resource'=>'true').must_equal [412, '']
    end
  end

  describe 'for POST requests' do
    def res(a={})
      super(a.merge('REQUEST_METHOD'=>'POST'))
    end

    it "sets etag if no If-None-Match" do
      res.must_equal [200, 'ok']
    end

    it "sets etag and returns 412 if If-None-Match is * and it is not a new resource" do
      res('HTTP_IF_NONE_MATCH' => '*', 'new_resource'=>'false').must_equal [412, '']
    end

    it "sets etag and if If-None-Match is *" do
      res('HTTP_IF_NONE_MATCH' => '*').must_equal [200, 'ok']
    end

    it "sets etag and returns 412 if If-None-Match is etag" do
      res('HTTP_IF_NONE_MATCH' => '"foo"').must_equal [412, '']
    end

    it "sets etag and returns 412 if If-None-Match includes etag" do
      res('HTTP_IF_NONE_MATCH' => '"bar", "foo"').must_equal [412, '']
    end

    it "sets etag if If-None-Match does not include etag" do
      res('HTTP_IF_NONE_MATCH' => '"bar", "baz"').must_equal [200, 'ok']
    end

    it "sets etag and does not change status code if status code set and not 2xx or 304 if If-None-Match is etag" do
      res('HTTP_IF_NONE_MATCH' => '"foo"', 'status'=>499).must_equal [499, 'ok']
    end

    it "sets etag and returns 304 if status code set to 2xx if If-None-Match is etag" do
      res('HTTP_IF_NONE_MATCH' => '"foo"', 'status'=>201).must_equal [412, '']
    end

    it "sets etag and returns 304 if status code is already 304 if If-None-Match is etag" do
      res('HTTP_IF_NONE_MATCH' => '"foo"', 'status'=>304).must_equal [412, '']
    end

    it "sets etag if If-Match is * and this is not a new resource" do
      res('HTTP_IF_MATCH' => '*', 'new_resource'=>'false').must_equal [200, 'ok']
    end

    it "sets etag if If-Match is etag" do
      res('HTTP_IF_MATCH' => '"foo"').must_equal [200, 'ok']
    end

    it "sets etag if If-Match includes etag" do
      res('HTTP_IF_MATCH' => '"bar", "foo"').must_equal [200, 'ok']
    end

    it "sets etag and returns 412 if If-Match is * for new resources" do
      res('HTTP_IF_MATCH' => '*').must_equal [412, '']
    end

    it "sets etag if If-Match does not include etag" do
      res('HTTP_IF_MATCH' => '"bar", "baz"', 'new_resource'=>'true').must_equal [412, '']
    end
  end
end

require_relative "../spec_helper"

describe "path plugin" do 
  def path_app(*args, **kw, &block)
    app(:bare) do
      plugin :path
      path(*args, **kw, &block)
      route{|r| send(r.path_info[1, 1000])}
    end
  end

  def path_script_name_app(*args, **kw, &block)
    app(:bare) do
      opts[:add_script_name] = true
      plugin :path
      path(*args, **kw, &block)
      route{|r| send(r.path_info[1, 1000])}
    end
  end

  def path_block_app(b, *args, **kw, &block)
    path_app(*args, **kw, &block)
    app.route{|r| send(r.path_info[1, 1000], &b)}
  end

  it "adds path method for defining named paths" do
    app(:bare) do
      plugin :path
      path :foo, "/foo"
      path :bar do |o|
        "/bar/#{o}"
      end
      path :baz do |&block|
        "/baz/#{block.call}"
      end

      route do |r|
        "#{foo_path}#{bar_path('a')}#{baz_path{'b'}}"
      end
    end

    body.must_equal '/foo/bar/a/baz/b'
  end

  it "raises if both path and block are given" do
    app.plugin :path
    proc{app.path(:foo, '/foo'){}}.must_raise(Roda::RodaError)
  end

  it "raises if neither path nor block are given" do
    app.plugin :path
    proc{app.path(:foo)}.must_raise(Roda::RodaError)
  end

  deprecated "raises if two options hashes are given" do
    app.plugin :path
    proc{app.path(:foo, {:name=>'a'}, {:add_script_name=>true}, **{})}.must_raise(Roda::RodaError)
    proc{app.path(:foo, {:name=>'a', :add_script_name=>true}, {:add_script_name=>true}, **{})}.must_raise(Roda::RodaError)
  end

  deprecated "supports :name option for naming the method using positional hash" do
    path_app(:foo, {:name=>'foobar_route'}){"/bar/foo"}
    body("/foobar_route").must_equal "/bar/foo"
  end

  it "supports :name option for naming the method" do
    path_app(:foo, :name=>'foobar_route'){"/bar/foo"}
    body("/foobar_route").must_equal "/bar/foo"
  end

  it "supports :add_script_name option for automatically adding the script name" do
    path_app(:foo, :add_script_name=>true){"/bar/foo"}
    body("/foo_path", 'SCRIPT_NAME'=>'/baz').must_equal "/baz/bar/foo"
  end

  it "respects :add_script_name app option for automatically adding the script name" do
    path_script_name_app(:foo){"/bar/foo"}
    body("/foo_path", 'SCRIPT_NAME'=>'/baz').must_equal "/baz/bar/foo"
  end

  it "supports :add_script_name=>false option for not automatically adding the script name" do
    path_script_name_app(:foo, :add_script_name=>false){"/bar/foo"}
    body("/foo_path", 'SCRIPT_NAME'=>'/baz').must_equal "/bar/foo"
  end

  it "respects :add_script_name app option for automatically adding the script name for url methods" do
    path_script_name_app(:foo, :url=>true){"/bar/foo"}
    body("/foo_url", 'SCRIPT_NAME'=>'/baz', 'HTTP_HOST'=>'example.org', "rack.url_scheme"=>'http', 'SERVER_PORT'=>'80').must_equal "http://example.org/baz/bar/foo"
  end

  it "supports :add_script_name=>false option for not automatically adding the script name for url methods" do
    path_script_name_app(:foo, :add_script_name=>false, :url=>true){"/bar/foo"}
    body("/foo_url", 'SCRIPT_NAME'=>'/baz', 'HTTP_HOST'=>'example.org', "rack.url_scheme"=>'http', 'SERVER_PORT'=>'80').must_equal "http://example.org/bar/foo"
  end

  it "supports path method accepting a block when using :add_script_name" do
    path_block_app(lambda{"c"}, :foo, :add_script_name=>true){|&block| "/bar/foo/#{block.call}"}
    body("/foo_path", 'SCRIPT_NAME'=>'/baz').must_equal "/baz/bar/foo/c"
  end

  it "supports :relative option for returning paths relative to the current request" do
    app(:bare) do
      plugin :path
      path("bar", :relative=>true){"/bar/foo"}
      route{|r| bar_path}
    end
    body.must_equal "./bar/foo"
    body('/a').must_equal "./bar/foo"
    body('/a/').must_equal "../bar/foo"
    body('/a/b/c/d').must_equal "../../../bar/foo"
    body('/a/b/c/d', "SCRIPT_NAME"=>"/e").must_equal "../../../../e/bar/foo"
  end

  it "raises Error if :relative option to be used with :url or :url_only options" do
    app.plugin :path
    proc{app.path("bar", :relative=>true, :url=>true){"/bar/foo"}}.must_raise Roda::RodaError
    proc{app.path("bar", :relative=>true, :url_only=>true){"/bar/foo"}}.must_raise Roda::RodaError
  end

  it "supports :url option for also creating a *_url method" do
    path_app(:foo, :url=>true){"/bar/foo"}
    body("/foo_path", 'HTTP_HOST'=>'example.org', "rack.url_scheme"=>'http', 'SERVER_PORT'=>'80').must_equal "/bar/foo"
    body("/foo_url", 'HTTP_HOST'=>'example.org', "rack.url_scheme"=>'http', 'SERVER_PORT'=>'80').must_equal "http://example.org/bar/foo"
  end

  it "supports url method accepting a block when using :url" do
    path_block_app(lambda{"c"}, :foo, :url=>true){|&block| "/bar/foo/#{block.call}"}
    body("/foo_url", 'HTTP_HOST'=>'example.org', "rack.url_scheme"=>'http', 'SERVER_PORT'=>'80').must_equal "http://example.org/bar/foo/c"
  end

  it "supports url method name specified in :url option" do
    path_app(:foo, :url=>:foobar_uri){"/bar/foo"}
    body("/foo_path", 'HTTP_HOST'=>'example.org', "rack.url_scheme"=>'http', 'SERVER_PORT'=>'80').must_equal "/bar/foo"
    body("/foobar_uri", 'HTTP_HOST'=>'example.org', "rack.url_scheme"=>'http', 'SERVER_PORT'=>'80').must_equal "http://example.org/bar/foo"
  end

  it "supports :url_only option for not creating a path method" do
    path_app(:foo, :url_only=>true){"/bar/foo"}
    proc{body("/foo_path")}.must_raise(NoMethodError)
    body("/foo_url", 'HTTP_HOST'=>'example.org', "rack.url_scheme"=>'http', 'SERVER_PORT'=>'80').must_equal "http://example.org/bar/foo"
  end

  it "handles non-default ports in url methods" do
    path_app(:foo, :url=>true){"/bar/foo"}
    body("/foo_url", 'HTTP_HOST'=>'example.org:81', "rack.url_scheme"=>'http', 'SERVER_PORT'=>'81').must_equal "http://example.org:81/bar/foo"
  end

  if RUBY_VERSION >= "2.1"
    it "supports keyword argument when opts[:add_script_name] is true" do
      eval(<<-'RUBY')
        app(:bare) do
          opts[:add_script_name] = true
          plugin :path
          path(:foo) {|bar:| "/foo/#{bar}"}
          route{|r| foo_path(bar: "bar")}
        end
      RUBY

      body.must_equal "/foo/bar"
    end

    it "supports keyword arguments when :relative is true" do
      eval(<<-'RUBY')
        app(:bare) do
          plugin :path
          path(:foo, relative: true) {|bar:| "/foo/#{bar}"}
          route{|r| foo_path(bar: "bar")}
        end
      RUBY

      body.must_equal "./foo/bar"
    end

    it "supports keyword arguments when :url is true" do
      eval(<<-'RUBY')
        app(:bare) do
          plugin :path
          path(:foo, url: true) {|bar:| "/foo/#{bar}"}
          route{|r| foo_url(bar: "bar")}
        end
      RUBY

      body("/", 'HTTP_HOST'=>'example.org:81', "rack.url_scheme"=>'http', 'SERVER_PORT'=>'81').must_equal "http://example.org:81/foo/bar"
    end
  end
end

describe "path plugin" do 
  before do
    app(:bare) do
      plugin :path
      route do |r|
        r.get("url"){url(*env['rack.path'])}
        path(*env['rack.path'])
      end
    end

    c = Class.new{attr_accessor :a}
    app.path(c){|obj, *args| "/d/#{obj.a}/#{File.join(*args)}"}
    @obj = c.new
    @obj.a = 1
  end

  it "Roda#path respects classes and symbols registered via Roda.path" do
    # Strings
    body('rack.path'=>'/foo/bar').must_equal '/foo/bar'

    # Classes
    body('rack.path'=>@obj).must_equal '/d/1/'
    body('rack.path'=>[@obj, 'foo']).must_equal '/d/1/foo'
    body('rack.path'=>[@obj, 'foo', 'bar']).must_equal '/d/1/foo/bar'
  end

  it "Roda#path raises an error for an unrecognized class" do
    # Strings
    proc{body('rack.path'=>:foo)}.must_raise(Roda::RodaError)
  end

  it "Roda#path respects :add_script_name app option" do
    app.opts[:add_script_name] = true

    # Strings
    body('rack.path'=>'/foo/bar', 'SCRIPT_NAME'=>'/baz').must_equal '/baz/foo/bar'

    # Classes
    body('rack.path'=>@obj, 'SCRIPT_NAME'=>'/baz').must_equal '/baz/d/1/'
    body('rack.path'=>[@obj, 'foo'], 'SCRIPT_NAME'=>'/baz').must_equal '/baz/d/1/foo'
    body('rack.path'=>[@obj, 'foo', 'bar'], 'SCRIPT_NAME'=>'/baz').must_equal '/baz/d/1/foo/bar'
  end

  it "Roda#path works in subclasses" do
    old_app = @app
    @app = Class.new(@app)
    @app.route{|r| path('/a')}
    body.must_equal '/a'

    @app.path(String){|b| "/foo#{b}"}
    body.must_equal '/foo/a'

    @app = old_app
    body('rack.path'=>'/a').must_equal '/a'
  end

  it "Roda#url works similar to Roda#path but turns it into a full URL" do
    body("/url", 'rack.path'=>@obj, 'HTTP_HOST'=>'example.org', "rack.url_scheme"=>'http', 'SERVER_PORT'=>'80').must_equal 'http://example.org/d/1/'
    body("/url", 'rack.path'=>[@obj, 'foo'], 'HTTP_HOST'=>'example.org', "rack.url_scheme"=>'https', 'SERVER_PORT'=>'443').must_equal 'https://example.org/d/1/foo'
    body("/url", 'rack.path'=>[@obj, 'foo', 'bar'], 'HTTP_HOST'=>'example.org:81', "rack.url_scheme"=>'http', 'SERVER_PORT'=>'81').must_equal 'http://example.org:81/d/1/foo/bar'
  end

  it "registers classes by reference by default" do
    c1 = Class.new
    def c1.name; 'C'; end
    c2 = Class.new
    def c2.name; 'C'; end
    @app.path(c1){|_| '/c'}
    @app.route{|r| path(r.env['rack.c'])}
    body('rack.c'=>c1.new).must_equal '/c'
    proc{body('rack.c'=>c2.new)}.must_raise(Roda::RodaError)
  end

  it ":by_name plugin option registers classes by name" do
    c1 = Class.new
    def c1.name; 'C'; end
    c2 = Class.new
    def c2.name; 'C'; end
    @app.plugin :path, :by_name=>true
    @app.path(c1){|_| '/c'}
    @app.route{|r| path(r.env['rack.c'])}
    body('rack.c'=>c1.new).must_equal '/c'
    body('rack.c'=>c2.new).must_equal '/c'
  end

  it ":by_name plugin option works with string argument and the :class_name path method option" do
    c = Class.new
    def c.name; 'Roda::TestRodaPathPlugin'; end
    @app.plugin :path, :by_name=>true
    @app.path('Roda::TestRodaPathPlugin', :class_name=>true){|_| '/c'}
    @app.route{|r| path(r.env['rack.c'])}
    body('rack.c'=>c.new).must_equal '/c'
  end

  it ":by_name plugin option works with symbol argument and the :class_name path method option" do
    c = Class.new
    def c.name; 'TestRodaPathPlugin'; end
    @app.plugin :path, :by_name=>true
    @app.path(:TestRodaPathPlugin, :class_name=>true){|_| '/c'}
    @app.route{|r| path(r.env['rack.c'])}
    body('rack.c'=>c.new).must_equal '/c'
  end

  it "string argument and the :class_name path method option works without :by_name plugin option" do
    begin
      c = Class.new
      def c.name; 'Roda::TestRodaPathPlugin'; end
      Roda.const_set(:TestRodaPathPlugin, c)
      @app.plugin :path
      @app.path('Roda::TestRodaPathPlugin', :class_name=>true){|_| '/c'}
      @app.route{|r| path(r.env['rack.c'])}
      body('rack.c'=>c.new).must_equal '/c'
    ensure
      Roda.send(:remove_const, :TestRodaPathPlugin)
    end
  end

  it "symbol argument and the :class_name path method option works without :by_name plugin option" do
    begin
      c = Class.new
      def c.name; 'TestRodaPathPlugin'; end
      Object.const_set(:TestRodaPathPlugin, c)
      @app.plugin :path
      @app.path(:TestRodaPathPlugin, :class_name=>true){|_| '/c'}
      @app.route{|r| path(r.env['rack.c'])}
      body('rack.c'=>c.new).must_equal '/c'
    ensure
      Object.send(:remove_const, :TestRodaPathPlugin)
    end
  end

  it ":class_name path method option raises for invalid class names" do
    @app.plugin :path
    proc{@app.path(:testRodaPathPlugin, :class_name=>true){|_| '/c'}}.must_raise Roda::RodaError
  end

  it ":by_name plugin option defaults to true in development" do
    with_rack_env('development') do
      app(:path){|_|}
    end
    app.opts[:path_class_by_name].must_equal true
    app(:path){|_|}
    app.opts[:path_class_by_name].must_equal false
  end

  deprecated "Roda.path_block returns the block used when using by_name option" do
    c = Class.new
    b = proc{|x| x.to_s}
    @app.plugin :path, by_name: true
    @app.path(c, &b)
    # Work around minitest bug
    app.path_block(c).must_equal b
  end

  deprecated "Roda.path_block returns the block used" do
    c = Class.new
    b = proc{|x| x.to_s}
    @app.path(c, &b)
    # Work around minitest bug
    app.path_block(c).must_equal b
  end

  deprecated "Roda.path_classes returns a hash with class keys and block values" do
    c = Class.new
    b = proc{|x| x.to_s}
    @app.path(c, &b)
    app.path_classes[c].must_equal b
  end

  it "Roda.path doesn't work with classes without blocks" do
    proc{app.path(Class.new)}.must_raise(Roda::RodaError)
  end

  it "Roda.path doesn't work with classes with paths or options" do
    proc{app.path(Class.new, '/a'){}}.must_raise(Roda::RodaError)
    deprecated do
      proc{app.path(Class.new, nil, {:a=>1}){}}.must_raise(Roda::RodaError)
    end if RUBY_VERSION >= '3'
  end

  it "Roda.path doesn't work after freezing the app" do
    app.freeze
    proc{app.path(Class.new){|obj| ''}}.must_raise
  end

  it "works if the plugin is loaded twice" do
    app(:bare) do
      plugin :path
      plugin :path
      path :foo, "/foo"

      route do |r|
        "#{foo_path}"
      end
    end

    body.must_equal '/foo'
  end
end


require_relative "../spec_helper"
require 'fileutils'

run_tests = true
begin
  begin
    require 'tilt'
  rescue LoadError
    warn "tilt not installed, skipping assets plugin test"
    run_tests = false
  end
end

if run_tests
  pid_dir = "spec/pid-#{$$}"
  assets_dir = File.join(pid_dir, "assets")
  metadata_file = File.expand_path(File.join(assets_dir, 'precompiled.json'))
  importdep_file = File.expand_path(File.join(assets_dir, 'css/importdep.str'))
  js_file = File.expand_path(File.join(assets_dir, 'js/head/app.js'))
  css_file = File.expand_path(File.join(assets_dir, 'css/no_access.css'))
  describe 'assets plugin' do
    before(:all) do
      Dir.mkdir(pid_dir)
      FileUtils.cp_r('spec/assets', assets_dir)
      @js_mtime = File.mtime(js_file)
      @js_atime = File.atime(js_file)
      @css_mtime = File.mtime(css_file)
      @css_atime = File.atime(css_file)
    end
    before do
      app(:bare) do
        plugin :assets,
          :css => ['app.str', 'raw.css'],
          :js => { :head => ['app.js'] },
          :path => assets_dir,
          :public => pid_dir,
          :css_opts => {:cache=>false},
          :css_compressor => :none,
          :js_compressor => :none

        route do |r|
          response[RodaResponseHeaders::VARY] = env["VARY"] if env["VARY"]
          r.assets

          r.is 'test' do
            "#{assets(:css)}\n#{assets([:js, :head])}"
          end

          r.on 'paths_test' do
            css_paths = assets_paths(:css)
            js_paths = assets_paths([:js, :head])
            { 'css' => css_paths, 'js' => js_paths }.map do |k, a|
            "#{k}:#{a.class}:#{a.length}:#{a.join(',')}"
            end.join("\n")
          end

          r.on 'deprecated_paths_test' do
            empty_paths = assets_paths(:empty)
            { 'empty' => empty_paths }.map do |k, a|
            "#{k}:#{a.class}:#{a.length}:#{a.join(',')}"
            end.join("\n")
          end
        end
      end
    end
    after do
      File.utime(@js_atime, @js_mtime, js_file)
      File.utime(@css_atime, @css_mtime, css_file)
      File.delete(metadata_file) if File.file?(metadata_file)
      File.delete(importdep_file) if File.file?(importdep_file)
      FileUtils.rm_r(File.join(assets_dir, 'tmp')) if File.directory?(File.join(assets_dir, 'tmp'))
      FileUtils.rm_r(File.join(pid_dir, 'public')) if File.directory?(File.join(pid_dir, 'public'))
      FileUtils.rm(Dir["#{pid_dir}/app.*.{js,css}*"])
    end
    after(:all) do
      FileUtils.rm_r(pid_dir) if File.directory?(pid_dir)
    end

    def gunzip(body)
      Zlib::GzipReader.wrap(rack_input(body), &:read)
    end

    it 'assets_opts should use correct paths given options' do
      fpaths = [:js_path, :css_path, :compiled_js_path, :compiled_css_path]
      rpaths = [:js_prefix, :css_prefix, :compiled_js_prefix, :compiled_css_prefix]
      app.assets_opts.values_at(*fpaths).must_equal %w"js/ css/ app app".map{|s| File.join(Dir.pwd, assets_dir, s)}
      app.assets_opts.values_at(*rpaths).must_equal %w"assets/js/ assets/css/ assets/app assets/app"

      app.plugin :assets, :path=>'bar/', :public=>'foo/', :prefix=>'as/', :js_dir=>'j/', :css_dir=>'c/', :compiled_name=>'a'
      app.assets_opts.values_at(*fpaths).must_equal %w"bar/j/ bar/c/ foo/as/a foo/as/a".map{|s| File.join(Dir.pwd, s)}
      app.assets_opts.values_at(*rpaths).must_equal %w"as/j/ as/c/ as/a as/a"

      app.plugin :assets, :path=>'bar', :public=>'foo', :prefix=>'as', :js_dir=>'j', :css_dir=>'c', :compiled_name=>'a'
      app.assets_opts.values_at(*fpaths).must_equal %w"bar/j/ bar/c/ foo/as/a foo/as/a".map{|s| File.join(Dir.pwd, s)}
      app.assets_opts.values_at(*rpaths).must_equal %w"as/j/ as/c/ as/a as/a"

      app.plugin :assets, :compiled_js_dir=>'cj', :compiled_css_dir=>'cs', :compiled_path=>'cp'
      app.assets_opts.values_at(*fpaths).must_equal %w"bar/j/ bar/c/ foo/cp/cj/a foo/cp/cs/a".map{|s| File.join(Dir.pwd, s)}
      app.assets_opts.values_at(*rpaths).must_equal %w"as/j/ as/c/ as/cj/a as/cs/a"

      app.plugin :assets, :compiled_js_route=>'cjr', :compiled_css_route=>'ccr', :js_route=>'jr', :css_route=>'cr'
      app.assets_opts.values_at(*fpaths).must_equal %w"bar/j/ bar/c/ foo/cp/cj/a foo/cp/cs/a".map{|s| File.join(Dir.pwd, s)}
      app.assets_opts.values_at(*rpaths).must_equal %w"as/jr/ as/cr/ as/cjr/a as/ccr/a"

      app.plugin :assets, :compiled_js_route=>'cj', :compiled_css_route=>'cs', :js_route=>'j', :css_route=>'c'
      app.assets_opts.values_at(*fpaths).must_equal %w"bar/j/ bar/c/ foo/cp/cj/a foo/cp/cs/a".map{|s| File.join(Dir.pwd, s)}
      app.assets_opts.values_at(*rpaths).must_equal %w"as/j/ as/c/ as/cj/a as/cs/a"

      app.plugin :assets
      app.assets_opts.values_at(*fpaths).must_equal %w"bar/j/ bar/c/ foo/cp/cj/a foo/cp/cs/a".map{|s| File.join(Dir.pwd, s)}
      app.assets_opts.values_at(*rpaths).must_equal %w"as/j/ as/c/ as/cj/a as/cs/a"

      app.plugin :assets, :compiled_js_dir=>'', :compiled_css_dir=>nil, :compiled_js_route=>nil, :compiled_css_route=>nil
      app.assets_opts.values_at(*fpaths).must_equal %w"bar/j/ bar/c/ foo/cp/a foo/cp/a".map{|s| File.join(Dir.pwd, s)}
      app.assets_opts.values_at(*rpaths).must_equal %w"as/j/ as/c/ as/a as/a"

      app.plugin :assets, :js_dir=>'', :css_dir=>nil, :js_route=>nil, :css_route=>nil
      app.assets_opts.values_at(*fpaths).must_equal %w"bar/ bar/ foo/cp/a foo/cp/a".map{|s| File.join(Dir.pwd, s)}
      app.assets_opts.values_at(*rpaths).must_equal %w"as/ as/ as/a as/a"

      app.plugin :assets, :public=>''
      app.assets_opts.values_at(*fpaths).must_equal %w"bar/ bar/ cp/a cp/a".map{|s| File.join(Dir.pwd, s)}
      app.assets_opts.values_at(*rpaths).must_equal %w"as/ as/ as/a as/a"

      app.plugin :assets, :path=>'', :compiled_path=>nil
      app.assets_opts.values_at(*fpaths).must_equal ['', '', 'a', 'a'].map{|s| File.join(Dir.pwd, s)}
      app.assets_opts.values_at(*rpaths).must_equal ['as/', 'as/', 'as/a', 'as/a']

      app.plugin :assets, :prefix=>''
      app.assets_opts.values_at(*fpaths).must_equal ['', '', 'a', 'a'].map{|s| File.join(Dir.pwd, s)}
      app.assets_opts.values_at(*rpaths).must_equal ['', '', 'a', 'a']

      app.plugin :assets, :compiled_name=>nil
      app.assets_opts.values_at(*fpaths).must_equal ['', ''].map{|s| File.join(Dir.pwd, s)} + ['', ''].map{|s| File.join(Dir.pwd, s).chop}
      app.assets_opts.values_at(*rpaths).must_equal ['', '', '', '']
    end

    it 'assets_opts should use headers and dependencies given options' do
      keys = [:css_headers, :js_headers, :dependencies]
      asset_opts_must_equal = lambda do |array|
        app.assets_opts.values_at(*keys).must_be(:==, array)
      end
      asset_opts_must_equal.call [{RodaResponseHeaders::CONTENT_TYPE=>"text/css; charset=UTF-8"}, {RodaResponseHeaders::CONTENT_TYPE=>"application/javascript; charset=UTF-8"}, {}]

      app.plugin :assets, :headers=>{'a'=>'b'}, :dependencies=>{'a'=>'b'}
      asset_opts_must_equal.call [{RodaResponseHeaders::CONTENT_TYPE=>"text/css; charset=UTF-8", 'a'=>'b'}, {RodaResponseHeaders::CONTENT_TYPE=>"application/javascript; charset=UTF-8", 'a'=>'b'}, {'a'=>'b'}]

      app.plugin :assets, :css_headers=>{'c'=>'d'}, :js_headers=>{'e'=>'f'}, :dependencies=>{'c'=>'d'}
      asset_opts_must_equal.call [{RodaResponseHeaders::CONTENT_TYPE=>"text/css; charset=UTF-8", 'a'=>'b', 'c'=>'d'}, {RodaResponseHeaders::CONTENT_TYPE=>"application/javascript; charset=UTF-8", 'a'=>'b', 'e'=>'f'}, {'a'=>'b', 'c'=>'d'}]

      app.plugin :assets
      asset_opts_must_equal.call [{RodaResponseHeaders::CONTENT_TYPE=>"text/css; charset=UTF-8", 'a'=>'b', 'c'=>'d'}, {RodaResponseHeaders::CONTENT_TYPE=>"application/javascript; charset=UTF-8", 'a'=>'b', 'e'=>'f'}, {'a'=>'b', 'c'=>'d'}]

      app.plugin :assets
      asset_opts_must_equal.call [{RodaResponseHeaders::CONTENT_TYPE=>"text/css; charset=UTF-8", 'a'=>'b', 'c'=>'d'}, {RodaResponseHeaders::CONTENT_TYPE=>"application/javascript; charset=UTF-8", 'a'=>'b', 'e'=>'f'}, {'a'=>'b', 'c'=>'d'}]

      app.plugin :assets, :headers=>{RodaResponseHeaders::CONTENT_TYPE=>'C', 'e'=>'g'}
      asset_opts_must_equal.call [{RodaResponseHeaders::CONTENT_TYPE=>"C", 'a'=>'b', 'c'=>'d', 'e'=>'g'}, {RodaResponseHeaders::CONTENT_TYPE=>"C", 'a'=>'b', 'e'=>'f'}, {'a'=>'b', 'c'=>'d'}]

      app.plugin :assets, :css_headers=>{'a'=>'b1'}, :js_headers=>{'e'=>'f1'}, :dependencies=>{'c'=>'d1'}
      asset_opts_must_equal.call [{RodaResponseHeaders::CONTENT_TYPE=>"C", 'a'=>'b1', 'c'=>'d', 'e'=>'g'}, {RodaResponseHeaders::CONTENT_TYPE=>"C", 'a'=>'b', 'e'=>'f1'}, {'a'=>'b', 'c'=>'d1'}]
    end

    it 'assets_paths should return arrays of source paths' do
      html = body('/paths_test')
      html.scan('css:Array:2:/assets/css/app.str,/assets/css/raw.css').length.must_equal 1
      html.scan('js:Array:1:/assets/js/head/app.js').length.must_equal 1
    end

    deprecated 'assets_paths should warn for invalid asset type' do
      html = body('/deprecated_paths_test')
      html.scan('empty:Array:0').length.must_equal 1
    end

    it 'assets_paths should return the compiled path in an array' do
      app.compile_assets
      html = body('/paths_test')
      css_hash = app.assets_opts[:compiled]['css']
      js_hash = app.assets_opts[:compiled]['js.head']
      html.scan("css:Array:1:/assets/app.#{css_hash}.css").length.must_equal 1
      html.scan("js:Array:1:/assets/app.head.#{js_hash}.js").length.must_equal 1
    end

    it 'assets_paths should return arrays of relative source paths if the :relative_paths plugin option is used' do
      app.plugin :assets, :relative_paths=>true

      html = body('/paths_test')
      html.scan('css:Array:2:./assets/css/app.str,./assets/css/raw.css').length.must_equal 1
      html.scan('js:Array:1:./assets/js/head/app.js').length.must_equal 1

      html = body('/paths_test/foo')
      html.scan('css:Array:2:../assets/css/app.str,../assets/css/raw.css').length.must_equal 1
      html.scan('js:Array:1:../assets/js/head/app.js').length.must_equal 1

      html = body('/paths_test/foo/')
      html.scan('css:Array:2:../../assets/css/app.str,../../assets/css/raw.css').length.must_equal 1
      html.scan('js:Array:1:../../assets/js/head/app.js').length.must_equal 1

      html = body('/paths_test/foo/bar')
      html.scan('css:Array:2:../../assets/css/app.str,../../assets/css/raw.css').length.must_equal 1
      html.scan('js:Array:1:../../assets/js/head/app.js').length.must_equal 1
    end

    it 'assets_paths should use relative paths for compiled paths if the :relative_paths plugin option is used' do
      app.plugin :assets, :relative_paths=>true
      app.compile_assets
      css_hash = app.assets_opts[:compiled]['css']
      js_hash = app.assets_opts[:compiled]['js.head']

      html = body('/paths_test')
      html.scan("css:Array:1:./assets/app.#{css_hash}.css").length.must_equal 1
      html.scan("js:Array:1:./assets/app.head.#{js_hash}.js").length.must_equal 1

      html = body('/paths_test/foo')
      html.scan("css:Array:1:../assets/app.#{css_hash}.css").length.must_equal 1
      html.scan("js:Array:1:../assets/app.head.#{js_hash}.js").length.must_equal 1

      html = body('/paths_test/foo/')
      html.scan("css:Array:1:../../assets/app.#{css_hash}.css").length.must_equal 1
      html.scan("js:Array:1:../../assets/app.head.#{js_hash}.js").length.must_equal 1
    end

    it 'should handle rendering assets, linking to them, and accepting requests for them when not compiling' do
      html = body('/test')
      html.scan(/<link/).length.must_equal 2
      html =~ %r{href="(/assets/css/app\.str)"}
      css = body($1)
      html =~ %r{href="(/assets/css/raw\.css)"}
      css2 = body($1)
      html.scan(/<script/).length.must_equal 1
      html =~ %r{src="(/assets/js/head/app\.js)"}
      js = body($1)
      css.must_match(/color: red;/)
      css2.must_match(/color: blue;/)
      js.must_include('console.log')
    end

    it 'should handle rendering assets, linking to them, and accepting requests for them when :timestamp_paths plugin option is used' do
      app.plugin :assets, :timestamp_paths=>true
      html = body('/test')
      html.scan(/<link/).length.must_equal 2
      html =~ %r{href="(/assets/css/\d+/app\.str)"}
      css = body($1)
      html =~ %r{href="(/assets/css/\d+/raw\.css)"}
      css2 = body($1)
      html.scan(/<script/).length.must_equal 1
      html =~ %r{src="(/assets/js/\d+/head/app\.js)"}
      js = body($1)
      css.must_match(/color: red;/)
      css2.must_match(/color: blue;/)
      js.must_include('console.log')
    end

    it 'should handle rendering assets, linking to them, and accepting requests for them when :timestamp_paths plugin option is used with string value' do
      app.plugin :assets, :timestamp_paths=>'-'
      html = body('/test')
      html.scan(/<link/).length.must_equal 2
      html =~ %r{href="(/assets/css/\d+-app\.str)"}
      css = body($1)
      html =~ %r{href="(/assets/css/\d+-raw\.css)"}
      css2 = body($1)
      html.scan(/<script/).length.must_equal 1
      html =~ %r{src="(/assets/js/\d+-head/app\.js)"}
      js = body($1)
      css.must_match(/color: red;/)
      css2.must_match(/color: blue;/)
      js.must_include('console.log')
    end

    it 'should not handle non-GET requests for asset rouets' do
      html = body('/test')
      html =~ %r{href="(/assets/css/app\.str)"}
      html.scan(/<link/).length.must_equal 2
      html =~ %r{href="(/assets/css/app\.str)"}
      status($1, 'REQUEST_METHOD'=>'POST').must_equal 404
      html =~ %r{href="(/assets/css/raw\.css)"}
      status($1, 'REQUEST_METHOD'=>'POST').must_equal 404
      html.scan(/<script/).length.must_equal 1
      html =~ %r{src="(/assets/js/head/app\.js)"}
      status($1, 'REQUEST_METHOD'=>'POST').must_equal 404
    end

    it 'should handle early hints if the :early_hints option is used' do
      app.plugin :assets, :early_hints=>true
      eh = []
      html = body('/test', 'rack.early_hints'=>proc{|h| eh << h})
      css_eh = ["</assets/css/app.str>; rel=preload; as=style", "</assets/css/raw.css>; rel=preload; as=style"]
      js_eh = ["</assets/js/head/app.js>; rel=preload; as=script"]
      if Rack.release < '3'
        css_eh = css_eh.join("\n")
        js_eh = js_eh.join("\n")
      end
      eh.must_equal [
        {Roda::RodaResponseHeaders::LINK=>css_eh},
        {Roda::RodaResponseHeaders::LINK=>js_eh}
      ]
      html.scan(/<link/).length.must_equal 2
      html =~ %r{href="(/assets/css/app\.str)"}
      css = body($1)
      html =~ %r{href="(/assets/css/raw\.css)"}
      css2 = body($1)
      html.scan(/<script/).length.must_equal 1
      html =~ %r{src="(/assets/js/head/app\.js)"}
      js = body($1)
      css.must_match(/color: red;/)
      css2.must_match(/color: blue;/)
      js.must_include('console.log')
    end

    it 'should handle rendering assets, linking to them, and accepting requests for them when :add_script_name app option is used' do
      app.opts[:add_script_name] = true
      app.plugin :assets
      html = body('/test', 'SCRIPT_NAME'=>'/foo')
      html.scan(/<link/).length.must_equal 2
      html =~ %r{href="/foo(/assets/css/app\.str)"}
      css = body($1)
      html =~ %r{href="/foo(/assets/css/raw\.css)"}
      css2 = body($1)
      html.scan(/<script/).length.must_equal 1
      html =~ %r{src="/foo(/assets/js/head/app\.js)"}
      js = body($1)
      css.must_match(/color: red;/)
      css2.must_match(/color: blue;/)
      js.must_include('console.log')
    end

    it 'should handle rendering assets, linking to them, and accepting requests for them when not compiling, with different options' do
      app.plugin :assets, :path=>pid_dir, :js_dir=>'assets/js', :css_dir=>'assets/css', :prefix=>'a',
        :js_route=>'foo', :css_route=>'bar', :add_suffix=>true, :css_opts=>{:style=>:compressed}
      html = body('/test')
      html.scan(/<link/).length.must_equal 2
      html =~ %r{href="(/a/bar/app\.str.css)"}
      css = body($1)
      html =~ %r{href="(/a/bar/raw\.css.css)"}
      css2 = body($1)
      html.scan(/<script/).length.must_equal 1
      html =~ %r{src="(/a/foo/head/app\.js.js)"}
      js = body($1)
      css.must_match(/color: red;/)
      css2.must_match(/color: blue;/)
      js.must_include('console.log')
    end

    it 'should handle rendering assets, linking to them, and accepting requests for them when not compiling with a multi-level hash' do
      app.plugin :assets, :path=>pid_dir, :js_dir=>nil, :css_dir=>nil, :prefix=>nil,
        :css=>{:assets=>{:css=>%w'app.str raw.css'}}, :js=>{:assets=>{:js=>{:head=>'app.js'}}}
      app.route do |r|
        r.assets
        r.is 'test' do
          "#{assets([:css, :assets, :css])}\n#{assets([:js, :assets, :js, :head])}"
        end
      end
      html = body('/test')
      html.scan(/<link/).length.must_equal 2
      html =~ %r{href="(/assets/css/app\.str)"}
      css = body($1)
      html =~ %r{href="(/assets/css/raw\.css)"}
      css2 = body($1)
      html.scan(/<script/).length.must_equal 1
      html =~ %r{src="(/assets/js/head/app\.js)"}
      js = body($1)
      css.must_match(/color: red;/)
      css2.must_match(/color: blue;/)
      js.must_include('console.log')
    end

    it 'should handle :group_subdirs => false' do
      app.plugin :assets, :path=>pid_dir, :js_dir=>nil, :css_dir=>nil, :prefix=>nil, :group_subdirs=>false,
        :css=>{:assets=>{:css=>%w'assets/css/app.str assets/css/raw.css'}}, :js=>{:assets=>{:js=>{:head=>'assets/js/head/app.js'}}}
      app.route do |r|
        r.assets
        r.is 'test' do
          "#{assets([:css, :assets, :css])}\n#{assets([:js, :assets, :js, :head])}"
        end
      end
      html = body('/test')
      html.scan(/<link/).length.must_equal 2
      html =~ %r{href="(/assets/css/app\.str)"}
      css = body($1)
      html =~ %r{href="(/assets/css/raw\.css)"}
      css2 = body($1)
      html.scan(/<script/).length.must_equal 1
      html =~ %r{src="(/assets/js/head/app\.js)"}
      js = body($1)
      css.must_match(/color: red;/)
      css2.must_match(/color: blue;/)
      js.must_include('console.log')
    end

    it 'should handle compressing using a proc' do
      compressor = lambda{|content| content.gsub(/[ \n]+/, "").gsub("'", '"')}
      app.plugin :assets, :css_compressor=>compressor, :js_compressor=>compressor
      app.compile_assets
      File.read(File.join(assets_dir, "app.#{app.assets_opts[:compiled]['css']}.css")).must_equal "body{color:red;}body{color:blue;}"
      File.read(File.join(assets_dir, "app.head.#{app.assets_opts[:compiled]['js.head']}.js")).must_equal 'console.log("test")'
    end

    deprecated 'should handle compressing using different libraries' do
      try_compressor = proc do |css, js|
        app.plugin :assets, :css_compressor=>css, :js_compressor=>js
        begin
          app.compile_assets
        rescue LoadError, Roda::RodaPlugins::Assets::CompressorNotFound
          next
        end
        File.read(File.join(assets_dir, "app.#{app.assets_opts[:compiled]['css']}.css")).must_match(/color: ?blue/)
        File.read(File.join(assets_dir, "app.head.#{app.assets_opts[:compiled]['js.head']}.js")).must_include('console.log')
      end

      try_compressor.call(nil, nil)
      try_compressor.call(:yui, :yui)
      try_compressor.call(:none, :closure)
      try_compressor.call(:none, :uglifier)
      try_compressor.call(:none, :minjs)
    end

    it 'should not try compressing if concat_only option is used' do
      try_compressor = proc do |css, js|
        app.plugin :assets, :css_compressor=>css, :js_compressor=>js, :concat_only=>true
        app.compile_assets
        File.read(File.join(assets_dir, "app.#{app.assets_opts[:compiled]['css']}.css")).must_include('color: blue')
        File.read(File.join(assets_dir, "app.head.#{app.assets_opts[:compiled]['js.head']}.js")).must_include('console.log')
      end

      try_compressor.call(nil, nil)
      try_compressor.call(:yui, :yui)
      try_compressor.call(:none, :closure)
      try_compressor.call(:none, :uglifier)
      try_compressor.call(:none, :minjs)
    end

    deprecated 'should handle custom compression methods that return nil by using uncompressed output' do
      app.plugin :assets, :css_compressor=>nil, :js_compressor=>nil
      app.define_singleton_method(:compress_js_yui){|*|}
      app.define_singleton_method(:compress_css_yui){|*|}
      app.compile_assets
      File.read(File.join(assets_dir, "app.#{app.assets_opts[:compiled]['css']}.css")).must_include('color: blue')
      File.read(File.join(assets_dir, "app.head.#{app.assets_opts[:compiled]['js.head']}.js")).must_include('console.log')
    end

    deprecated 'should try common compressors if the compressor option is nil' do
      compressor = lambda{|content| content.gsub(/[ \n]+/, "").gsub("'", '"')}
      app.plugin :assets, :css_compressor=>nil, :js_compressor=>nil
      app.define_singleton_method(:compress_js_yui, &compressor)
      app.define_singleton_method(:compress_css_yui, &compressor)
      app.compile_assets
      File.read(File.join(assets_dir, "app.#{app.assets_opts[:compiled]['css']}.css")).must_equal "body{color:red;}body{color:blue;}"
      File.read(File.join(assets_dir, "app.head.#{app.assets_opts[:compiled]['js.head']}.js")).must_equal 'console.log("test")'
    end

    it 'should handle compiling assets, linking to them, and accepting requests for them' do
      app.plugin :assets, :js=>{:head => %w'comment_1.js comment_2.js'}
      app.compile_assets
      html = body('/test')
      html.scan(/<script/).length.must_equal 1
      html =~ %r{src="(/assets/app\.head\.[a-f0-9]{64}\.js)"}
      js = body($1)
      js.must_equal <<END
// test
/*
a = 1;
*/
END
    end

    it 'should handle calling compile_assets multiple times' do
      app.plugin :assets, :js=>{:head => %w'comment_1.js comment_2.js'}
      app.compile_assets
      app.compile_assets
      html = body('/test')
      html.scan(/<script/).length.must_equal 1
      html =~ %r{src="(/assets/app\.head\.[a-f0-9]{64}\.js)"}
      js = body($1)
      js.must_equal <<END
// test
/*
a = 1;
*/
END
    end

    it 'should separate compiled assets with new lines' do
      app.compile_assets
      html = body('/test')
      html.scan(/<link/).length.must_equal 1
      html =~ %r{href="(/assets/app\.[a-f0-9]{64}\.css)"}
      css = body($1)
      html.scan(/<script/).length.must_equal 1
      html =~ %r{src="(/assets/app\.head\.[a-f0-9]{64}\.js)"}
      js = body($1)
      css.must_match(/color: ?red/)
      css.must_match(/color: ?blue/)
      js.must_include('console.log')
    end

    [[:sha256, 64, 44], [:sha384, 96, 64], [:sha512, 128, 88]].each do |algo, hex_length, base64_length|
      it "should handle :sri option for subresource integrity #{algo} when compiling assets" do
        app.plugin :assets, :sri=>algo
        app.compile_assets
        html = body('/test')
        html.scan(/<link/).length.must_equal 1
        html =~ %r|et" integrity="#{algo}-([^"]+)"|
        css_hash = $1
        css_hash.length.must_equal base64_length
        html =~ %r|href="(/assets/app\.[a-f0-9]{#{hex_length}}\.css)"|
        css = body($1)
        [Digest.const_get(algo.to_s.upcase).digest(css)].pack('m').tr("\n", "").must_equal css_hash
        html.scan(/<script/).length.must_equal 1
        html =~ %r|pt" integrity="#{algo}-([^"]+)"|
        js_hash = $1
        js_hash.length.must_equal base64_length
        html =~ %r|src="(/assets/app\.head\.[a-f0-9]{#{hex_length}}\.js)"|
        js = body($1)
        [Digest.const_get(algo.to_s.upcase).digest(js)].pack('m').tr("\n", "").must_equal js_hash
        css.must_match(/color: ?red/)
        css.must_match(/color: ?blue/)
        js.must_include('console.log')
      end
    end

    it "should handle :sri=>nil option for to disable subresource integrity when compiling assets" do
      app.plugin :assets, :sri=>nil
      app.compile_assets
      html = body('/test')
      html.scan(/<link/).length.must_equal 1
      html.scan(/<script/).length.must_equal 1
      html.wont_match %r|et" integrity="|
      html =~ %r|href="(/assets/app\.[a-f0-9]{64}\.css)"|
      css = body($1)
      html =~ %r|src="(/assets/app\.head\.[a-f0-9]{64}\.js)"|
      js = body($1)
      css.must_match(/color: ?red/)
      css.must_match(/color: ?blue/)
      js.must_include('console.log')
    end

    it 'should handle linking to compiled assets when a compiled asset host is used' do
      app.plugin :assets, :compiled_asset_host=>'https://cdn.example.com'
      app.compile_assets
      html = body('/test')
      html.scan(/<link/).length.must_equal 1
      html.must_match %r{href="https://cdn\.example\.com/assets/app\.[a-f0-9]{64}\.css"}
      html.scan(/<script/).length.must_equal 1
      html.must_match %r{src="https://cdn\.example\.com/assets/app\.head\.[a-f0-9]{64}\.js"}
    end

    it 'should not use relative paths when a compiled asset host is used' do
      app.plugin :assets, :compiled_asset_host=>'https://cdn.example.com', :relative_paths=>true
      app.compile_assets
      html = body('/test')
      html.scan(/<link/).length.must_equal 1
      html.must_match %r{href="https://cdn\.example\.com/assets/app\.[a-f0-9]{64}\.css"}
      html.scan(/<script/).length.must_equal 1
      html.must_match %r{src="https://cdn\.example\.com/assets/app\.head\.[a-f0-9]{64}\.js"}
    end

    it 'should handle linking to compiled assets when a compiled asset host is used' do
      app.plugin :assets, :compiled_asset_host=>'https://cdn.example.com'
      app.compile_assets
      html = body('/test')
      html.scan(/<link/).length.must_equal 1
      html.must_match %r{href="https://cdn\.example\.com/assets/app\.[a-f0-9]{64}\.css"}
      html.scan(/<script/).length.must_equal 1
      html.must_match %r{src="https://cdn\.example\.com/assets/app\.head\.[a-f0-9]{64}\.js"}
    end

    it 'should handle compiling assets, linking to them, and accepting requests for them when :gzip is set' do
      app.plugin :assets, :gzip=>true
      app.compile_assets
      html = body('/test')
      html.scan(/<link/).length.must_equal 1
      html =~ %r{href="(/assets/app\.[a-f0-9]{64}\.css)"}
      css_path = $1
      html.scan(/<script/).length.must_equal 1
      html =~ %r{src="(/assets/app\.head\.[a-f0-9]{64}\.js)"}
      js_path = $1

      css = body(css_path)
      js = body(js_path)
      css.must_match(/color: ?red/)
      css.must_match(/color: ?blue/)
      js.must_include('console.log')

      _, h, b = req(css_path, 'HTTP_ACCEPT_ENCODING'=>'deflate, gzip')
      h[RodaResponseHeaders::VARY].must_equal "Accept-Encoding"
      css = gunzip(b.join)
      _, h, b = req(js_path, 'HTTP_ACCEPT_ENCODING'=>'deflate, gzip', 'VARY'=>"Foo")
      h[RodaResponseHeaders::VARY].must_equal "Foo, Accept-Encoding"
      js = gunzip(b.join)
      css.must_match(/color: ?red/)
      css.must_match(/color: ?blue/)
      js.must_include('console.log')
    end

    it 'should handle compiling assets, linking to them, and accepting requests for them when :add_script_name app option is used' do
      app.opts[:add_script_name] = true
      app.plugin :assets
      app.compile_assets
      html = body('/test', 'SCRIPT_NAME'=>'/foo')
      html =~ %r{href="/foo(/assets/app\.[a-f0-9]{64}\.css)"}
      css = body($1)
      html.scan(/<script/).length.must_equal 1
      html =~ %r{src="/foo(/assets/app\.head\.[a-f0-9]{64}\.js)"}
      js = body($1)
      css.must_match(/color: ?red/)
      css.must_match(/color: ?blue/)
      js.must_include('console.log')
    end

    it 'should handle compiling assets, linking to them, and accepting requests for them, with different options' do
      app.plugin :assets, :compiled_path=>nil, :js_dir=>'assets/js', :css_dir=>'assets/css', :prefix=>'a',
        :public=>assets_dir, :path=>pid_dir, :compiled_js_route=>'foo', :compiled_css_route=>'bar'
      app.compile_assets
      html = body('/test')
      html.scan(/<link/).length.must_equal 1
      html =~ %r{href="(/a/bar/app\.[a-f0-9]{64}\.css)"}
      css = body($1)
      html.scan(/<script/).length.must_equal 1
      html =~ %r{src="(/a/foo/app\.head\.[a-f0-9]{64}\.js)"}
      js = body($1)
      css.must_match(/color: ?red/)
      css.must_match(/color: ?blue/)
      js.must_include('console.log')
    end

    [
      ['', {}, '/assets/', '/assets/', 'app', 'assets/app'],
      [' and :compiled_*_route', {:compiled_css_route=>'bar', :compiled_js_route=>'foo'}, '/assets/bar/', '/assets/foo/', 'app', 'assets/app'],
      [' and empty :prefix', {:prefix=>''}, '/', '/', 'app', 'app'],
      [' and :compiled_name with regexp metacharacters', {:compiled_name=>'a+b'}, '/assets/', '/assets/', 'a+b', 'assets/a+b'],
      [' and nil :compiled_name', {:compiled_name=>nil}, '/assets/', '/assets/', '', 'assets']
    ].each do |desc, opts, css_prefix, js_prefix, name, file_prefix|
      it "should handle compiling assets, linking to them, and accepting requests for them when :compiled_digest_segment#{desc} is used" do
        public_dir = File.join(pid_dir, 'public')
        app.plugin :assets, {:compiled_digest_segment=>true, :public=>public_dir}.merge(opts)
        app.compile_assets
        File.file?(File.join(public_dir, "#{file_prefix}.css")).must_equal true
        File.file?(File.join(public_dir, "#{file_prefix}.head.js")).must_equal true

        css_digest, js_digest = app.assets_opts[:compiled].values_at('css', 'js.head')
        css_path = "#{css_prefix}#{css_digest}/#{name}.css"
        js_path = "#{js_prefix}#{js_digest}/#{name}.head.js"
        html = body('/test')
        html.wont_include ' integrity="'
        html.scan(/<link/).length.must_equal 1
        html[/href="([^"]+)"/, 1].must_equal css_path
        html.scan(/<script/).length.must_equal 1
        html[/src="([^"]+)"/, 1].must_equal js_path

        css = body(css_path)
        css.must_match(/color: ?red/)
        css.must_match(/color: ?blue/)
        js = body(js_path)
        js.must_include('console.log')

        # Digests for previous versions return the current version
        body("#{css_prefix}0123abcdef/#{name}.css").must_equal css
        body("#{js_prefix}0123abcdef/#{name}.head.js").must_equal js

        status("#{css_prefix}#{name}.css").must_equal 404
        status("#{css_prefix}not-hex/#{name}.css").must_equal 404
        status("#{js_prefix}#{js_digest}/#{name}.js").must_equal 404
        status("#{js_prefix}#{js_digest}/#{name}.other.js").must_equal 404
      end
    end

    it 'should handle :compiled_digest_segment with :gzip' do
      app.plugin :assets, :compiled_digest_segment=>true, :gzip=>true, :public=>File.join(pid_dir, 'public')
      app.compile_assets
      js_path = body('/test')[/src="([^"]+)"/, 1]
      js = body(js_path)
      js.must_include('console.log')
      _, h, b = req(js_path, 'HTTP_ACCEPT_ENCODING'=>'deflate, gzip')
      h[RodaResponseHeaders::CONTENT_ENCODING].must_equal 'gzip'
      gunzip(b.join).must_equal js
    end

    it 'should handle :compiled_digest_segment with :compiled_asset_host' do
      app.plugin :assets, :compiled_digest_segment=>true, :compiled_asset_host=>'https://cdn.example.com', :public=>File.join(pid_dir, 'public')
      app.compile_assets
      html = body('/test')
      html.must_match %r{href="https://cdn\.example\.com/assets/[a-f0-9]{64}/app\.css"}
      html.must_match %r{src="https://cdn\.example\.com/assets/[a-f0-9]{64}/app\.head\.js"}
    end

    it 'should handle :compiled_digest_segment with a multi-level hash' do
      app.plugin :assets, :path=>pid_dir, :js_dir=>nil, :css_dir=>nil, :compiled_js_dir=>nil, :compiled_css_dir=>nil,
        :css=>{:assets=>{:css=>%w'app.str raw.css'}}, :js=>{:assets=>{:js=>{:head=>'app.js'}}},
        :compiled_digest_segment=>true, :public=>File.join(pid_dir, 'public')
      app.compile_assets
      app.route do |r|
        r.assets
        "#{assets([:css, :assets, :css])}\n#{assets([:js, :assets, :js, :head])}"
      end
      html = body
      html =~ %r{href="(/assets/[a-f0-9]{64}/app\.assets\.css\.css)"}
      body($1).must_match(/color: ?red/)
      html =~ %r{src="(/assets/[a-f0-9]{64}/app\.assets\.js\.head\.js)"}
      body($1).must_include('console.log')
    end

    it 'should handle rendering assets, linking to them, and accepting requests for them when not compiling with a multi-level hash' do
      app.plugin :assets, :path=>pid_dir, :js_dir=>nil, :css_dir=>nil, :compiled_js_dir=>nil, :compiled_css_dir=>nil,
        :css=>{:assets=>{:css=>%w'app.str raw.css'}}, :js=>{:assets=>{:js=>{:head=>'app.js'}}}
      app.compile_assets
      app.route do |r|
        r.assets
        r.is 'test' do
          "#{assets([:css, :assets, :css])}\n#{assets([:js, :assets, :js, :head])}"
        end
      end
      html = body('/test')
      html.scan(/<link/).length.must_equal 1
      html =~ %r{href="(/assets/app\.assets\.css\.[a-f0-9]{64}\.css)"}
      css = body($1)
      html.scan(/<script/).length.must_equal 1
      html =~ %r{src="(/assets/app\.assets\.js\.head\.[a-f0-9]{64}\.js)"}
      js = body($1)
      css.must_match(/color: ?red/)
      css.must_match(/color: ?blue/)
      js.must_include('console.log')
    end

    it 'should handle rendering assets, linking to them, and accepting requests for them when not compiling with a multi-level hash when :add_script_name app option is used' do
      app.opts[:add_script_name] = true
      app.plugin :assets, :path=>pid_dir, :js_dir=>nil, :css_dir=>nil, :compiled_js_dir=>nil, :compiled_css_dir=>nil,
        :css=>{:assets=>{:css=>%w'app.str raw.css'}}, :js=>{:assets=>{:js=>{:head=>'app.js'}}}
      app.compile_assets
      app.route do |r|
        r.assets
        r.is 'test' do
          "#{assets([:css, :assets, :css])}\n#{assets([:js, :assets, :js, :head])}"
        end
      end
      html = body('/test', 'SCRIPT_NAME'=>'/foo')
      html.scan(/<link/).length.must_equal 1
      html =~ %r{href="/foo(/assets/app\.assets\.css\.[a-f0-9]{64}\.css)"}
      css = body($1)
      html.scan(/<script/).length.must_equal 1
      html =~ %r{src="/foo(/assets/app\.assets\.js\.head\.[a-f0-9]{64}\.js)"}
      js = body($1)
      css.must_match(/color: ?red/)
      css.must_match(/color: ?blue/)
      js.must_include('console.log')
    end

    it 'should handle :group_subdirs => false when compiling' do
      app.plugin :assets, :path=>pid_dir, :js_dir=>nil, :css_dir=>nil, :compiled_js_dir=>nil, :compiled_css_dir=>nil, :group_subdirs=>false,
        :css=>{:assets=>{:css=>%w'assets/css/app.str assets/css/raw.css'}}, :js=>{:assets=>{:js=>{:head=>'assets/js/head/app.js'}}}
      app.compile_assets
      app.route do |r|
        r.assets
        r.is 'test' do
          "#{assets([:css, :assets, :css])}\n#{assets([:js, :assets, :js, :head])}"
        end
      end
      html = body('/test')
      html.scan(/<link/).length.must_equal 1
      html =~ %r{href="(/assets/app\.assets\.css\.[a-f0-9]{64}\.css)"}
      css = body($1)
      html.scan(/<script/).length.must_equal 1
      html =~ %r{src="(/assets/app\.assets\.js\.head\.[a-f0-9]{64}\.js)"}
      js = body($1)
      css.must_match(/color: ?red/)
      css.must_match(/color: ?blue/)
      js.must_include('console.log')
    end

    it 'should handle automatically creating directories when compiling assets' do
      app.plugin :assets, :public=>File.join(pid_dir, 'public')
      app.compile_assets
      html = body('/test')
      html.scan(/<link/).length.must_equal 1
      html =~ %r{href="(/assets/app\.[a-f0-9]{64}\.css)"}
      css = body($1)
      html.scan(/<script/).length.must_equal 1
      html =~ %r{src="(/assets/app\.head\.[a-f0-9]{64}\.js)"}
      js = body($1)
      css.must_match(/color: ?red/)
      css.must_match(/color: ?blue/)
      js.must_include('console.log')
    end

    it 'should handle compiling only css assets' do
      app.compile_assets(:css)
      html = body('/test')
      html.scan(/<link/).length.must_equal 1
      html =~ %r{href="(/assets/app\.[a-f0-9]{64}\.css)"}
      css = body($1)
      html.scan(/<script/).length.must_equal 0
      css.must_match(/color: ?red/)
      css.must_match(/color: ?blue/)
    end

    it 'should handle compiling only js assets' do
      app.compile_assets(:js)
      html = body('/test')
      html.scan(/<link/).length.must_equal 0
      html.scan(/<script/).length.must_equal 1
      html =~ %r{src="(/assets/app\.head\.[a-f0-9]{64}\.js)"}
      js = body($1)
      js.must_include('console.log')
    end

    it 'should handle compiling asset subfolders' do
      app.compile_assets([:js, :head])
      html = body('/test')
      html.scan(/<link/).length.must_equal 0
      html.scan(/<script/).length.must_equal 1
      html =~ %r{src="(/assets/app\.head\.[a-f0-9]{64}\.js)"}
      js = body($1)
      js.must_include('console.log')
    end

    it 'should handle compiling assets when only a single asset type is present' do
      app.plugin :assets, :css=>nil
      app.compile_assets
      html = body('/test')
      html.scan(/<link/).length.must_equal 0
      html.scan(/<script/).length.must_equal 1
      html =~ %r{src="(/assets/app\.head\.[a-f0-9]{64}\.js)"}
      js = body($1)
      js.must_include('console.log')
    end

    it 'should handle compiling assets when an empty array is used' do
      app.plugin :assets, :css=>[]
      app.compile_assets
      html = body('/test')
      html.scan(/<link/).length.must_equal 0
      html.scan(/<script/).length.must_equal 1
      html =~ %r{src="(/assets/app\.head\.[a-f0-9]{64}\.js)"}
      js = body($1)
      js.must_include('console.log')
    end

    it '#assets must_include attributes given' do
      app.allocate.assets([:js, :head], 'a'=>'b').must_equal '<script type="text/javascript" a="b" src="/assets/js/head/app.js"></script>'
    end

    it '#assets must_include type given' do
      app.allocate.assets([:js, :head], type: 'module').must_equal '<script type="module" src="/assets/js/head/app.js"></script>'
     end

    it '#assets should escape attribute values given' do
      app.allocate.assets([:js, :head], 'a'=>'b"e').must_equal '<script type="text/javascript" a="b&quot;e" src="/assets/js/head/app.js"></script>'
    end

    it 'requests for assets should return 304 if the asset has not been modified' do
      loc = '/assets/js/head/app.js'
      lm = header(RodaResponseHeaders::LAST_MODIFIED, loc)
      status(loc, 'HTTP_IF_MODIFIED_SINCE'=>lm).must_equal 304
      body(loc, 'HTTP_IF_MODIFIED_SINCE'=>lm).must_equal ''
    end

    it 'requests for assets should not return 304 if the asset has been modified' do
      loc = '/assets/js/head/app.js'
      lm = header(RodaResponseHeaders::LAST_MODIFIED, loc)
      File.utime(@js_atime, @js_mtime+1, js_file)
      status(loc, 'HTTP_IF_MODIFIED_SINCE'=>lm).must_equal 200
      body(loc, 'HTTP_IF_MODIFIED_SINCE'=>lm).must_include('console.log')
    end

    it 'requests for assets should return 304 if the dependency of an asset has not been modified' do
      app.plugin :assets, :dependencies=>{js_file=>css_file}
      loc = '/assets/js/head/app.js'
      lm = header(RodaResponseHeaders::LAST_MODIFIED, loc)
      status(loc, 'HTTP_IF_MODIFIED_SINCE'=>lm).must_equal 304
      body(loc, 'HTTP_IF_MODIFIED_SINCE'=>lm).must_equal ''
    end

    it 'requests for assets should return 200 if the dependency of an asset has been modified' do
      app.plugin :assets, :dependencies=>{js_file=>css_file}
      loc = '/assets/js/head/app.js'
      lm = header(RodaResponseHeaders::LAST_MODIFIED, loc)
      File.utime(@css_atime, [@css_mtime+2, @js_mtime+2].max, css_file)
      status(loc, 'HTTP_IF_MODIFIED_SINCE'=>lm).must_equal 200
      body(loc, 'HTTP_IF_MODIFIED_SINCE'=>lm).must_include('console.log')
    end

    it 'requests for assets should include modifications to content of dependencies' do
      File.open(File.join(assets_dir, 'css/importdep.str'), 'wb'){|f| f.write('body{color: blue;}')}
      app.plugin :assets, :css=>['import.str'],
        :dependencies=>{File.join(assets_dir, 'css/import.str')=>File.join(assets_dir, 'css/importdep.str')}
      app.plugin :render, :check_template_mtime=>true
      3.times do
        body('/assets/css/import.str').must_include('color: blue;')
      end
      File.open(File.join(assets_dir, 'css/importdep.str'), 'wb'){|f| f.write('body{color: red;}')}
      File.utime(Time.now+2, Time.now+4, File.join(assets_dir, 'css/importdep.str'))
      3.times do
        body('/assets/css/import.str').must_include('color: red;')
      end
    end

    it 'should do a terminal match for assets' do
      status('/assets/css/app.str/foo').must_equal 404
    end

    it 'should only allow files that you specify' do
      status('/assets/css/no_access.css').must_equal 404
    end

    it 'should not add routes for empty asset types' do
      app.plugin :assets, :css=>nil
      a = app::RodaRequest.assets_matchers
      a.length.must_equal 1
      a.first.length.must_equal 2
      a.first.first.must_equal :js
      'assets/js/head/app.js'.must_match a.first.last
      'assets/js/head/app2.js'.wont_match a.first.last
    end

    it 'should not add routes if no asset types' do
      app.plugin :assets, :js=>nil, :css=>nil
      app::RodaRequest.assets_matchers.must_equal []
    end

    it 'should support :postprocessor option' do
      postprocessor = lambda do |file, type, content|
        "file=#{file} type=#{type} tc=#{type.class} #{content.sub('color', 'font')}"
      end

      app.plugin :assets, :path=>pid_dir, :js_dir=>nil, :css_dir=>nil, :prefix=>nil,
        :postprocessor=>postprocessor,
        :css=>{:assets=>{:css=>%w'app.str'}}
      app.route do |r|
        r.assets
        r.is 'test' do
          "#{assets([:css, :assets, :css])}"
        end
      end
      html = body('/test')
      html.scan(/<link/).length.must_equal 1
      html =~ %r{href="(/assets/css/app\.str)"}
      css = body($1)
      css.must_match(/app\.str/)
      css.must_match(/type=css/)
      css.must_match(/tc=Symbol/)
      css.must_match(/font: red;/)
    end

    it 'should support :precompiled option' do
      app.plugin :assets, :precompiled=>metadata_file
      File.exist?(metadata_file).must_equal false
      app.allocate.assets([:js, :head]).must_equal '<script type="text/javascript"  src="/assets/js/head/app.js"></script>'

      app.compile_assets
      File.exist?(metadata_file).must_equal true
      app.allocate.assets([:js, :head]).must_match %r{src="(/assets/app\.head\.[a-f0-9]{64}\.js)"}

      app.plugin :assets, :precompiled=>false
      app.allocate.assets([:js, :head]).must_equal '<script type="text/javascript"  src="/assets/js/head/app.js"></script>'

      app.plugin :assets, :precompiled=>metadata_file
      app.allocate.assets([:js, :head]).must_match %r{src="(/assets/app\.head\.[a-f0-9]{64}\.js)"}
    end

    it 'should work correctly with json plugin when r.assets is the last method called' do
      app.plugin :assets
      app.plugin :json
      app.route do |r|
        r.assets
      end
      status.must_equal 404
    end

    it 'should work correctly when freezing request class' do
      app.plugin :assets,
          :css => 'raw.css',
          :path => assets_dir,
          :public => pid_dir,
          :css_opts => {:cache=>false},
          :css_compressor => :none
      app.plugin :freeze_request_response
      app.route do |r|
        r.assets
        "#{assets(:css)}"
      end
      app.freeze
      html = body
      html.scan(/<link/).length.must_equal 1
      html =~ %r{href="(/assets/css/raw.css)"}
      body($1).must_equal File.read(File.join(assets_dir, 'css', 'raw.css'))
    end
  end

  describe 'assets plugin' do
    it "app :root option affects :views default" do
      app.plugin :assets
      app.assets_opts[:path].must_equal File.join(Dir.pwd, 'assets')
      app.assets_opts[:js_path].must_equal File.join(Dir.pwd, 'assets/js/')
      app.assets_opts[:css_path].must_equal File.join(Dir.pwd, 'assets/css/')

      app.opts[:root] = '/foo'
      app.plugin :assets
      # Work around for Windows
      app.assets_opts[:path].sub(/\A\w:/, '').must_equal '/foo/assets'
      app.assets_opts[:js_path].sub(/\A\w:/, '').must_equal '/foo/assets/js/'
      app.assets_opts[:css_path].sub(/\A\w:/, '').must_equal '/foo/assets/css/'

      app.opts[:root] = '/foo/bar'
      app.plugin :assets
      app.assets_opts[:path].sub(/\A\w:/, '').must_equal '/foo/bar/assets'
      app.assets_opts[:js_path].sub(/\A\w:/, '').must_equal '/foo/bar/assets/js/'
      app.assets_opts[:css_path].sub(/\A\w:/, '').must_equal '/foo/bar/assets/css/'

      app.opts[:root] = nil
      app.plugin :assets
      app.assets_opts[:path].must_equal File.join(Dir.pwd, 'assets')
      app.assets_opts[:js_path].must_equal File.join(Dir.pwd, 'assets/js/')
      app.assets_opts[:css_path].must_equal File.join(Dir.pwd, 'assets/css/')
    end
  end
end

# frozen-string-literal: true

require 'rack/mime'

#
class Roda
  module RodaPlugins
    # The sinatra_helpers plugin ports some of the helper methods
    # defined in Sinatra::Helpers as of December 2014 to Roda.
    #
    # Unlike in Sinatra, the helper methods are added to either
    # the request or response classes instead of directly to
    # the scope of the route block.  However, for consistency
    # with Sinatra, delegate methods are added to the scope
    # of the route block that call the methods on the request
    # or response.  If you do not want to pollute the namespace
    # of the route block, you should load the plugin with the
    # <tt>delegate: false</tt> argument:
    #
    #   plugin :sinatra_helpers, delegate: false
    #
    # You can also use the +absolute_redirects+ and +prefixed_redirects+
    # keyword arguments when loading the plugin:
    #
    # +absolute_redirects+ :: Use an absolute URL when redirecting
    # +prefixed_redirects+ :: Prefix path with script name when redirecting
    #
    # == Class Methods Added
    #
    # The only class method added by this plugin is +mime_type+,
    # which is a shortcut for retrieving or setting MIME types
    # in Rack's MIME database:
    #
    #   Roda.mime_type 'csv' # => 'text/csv'
    #   Roda.mime_type 'foobar', 'application/foobar' # set
    #
    # == Request Methods Added 
    #
    # In addition to adding the following methods, this changes
    # +redirect+ to use a 303 response status code by default for
    # HTTP 1.1 non-GET requests.
    #
    # When adding delegate methods, a +logger+ method is added to
    # the route block scope that calls the +logger+ method on the request.
    # 
    # === +back+
    #
    # +back+ is an alias to referrer, so you can do:
    #
    #   r.redirect r.back
    #
    # === +error+
    #
    # +error+ sets the response status code to 500 (or a status code you provide),
    # and halts the request.  It takes an optional body:
    #
    #   r.error           # 500 response, empty boby
    #   r.error 501       # 501 response, empty body
    #   r.error 'b'       # 500 response, 'b' body
    #   r.error 501, 'b'  # 501 response, 'b' body
    #
    # === +not_found+
    #
    # +not_found+ sets the response status code to 404 and halts the request.
    # It takes an optional body:
    #
    #   r.not_found      # 404 response, empty body
    #   r.not_found 'b'  # 404 response, 'b' body
    #
    # === +uri+
    #
    # +uri+ by default returns absolute URIs that are prefixed
    # by the script name:
    #
    #   r.script_name # => '/foo'
    #   r.uri '/bar'          # => 'http://example.org/foo/bar'
    #
    # You can turn of the absolute or script name prefixing if you want:
    #
    #   r.uri '/bar', false        # => '/foo/bar'
    #   r.uri '/bar', true, false  # => 'http://example.org/bar'
    #   r.uri '/bar', false, false # => '/bar'
    #
    # This method is aliased as +url+ and +to+.
    #
    # === +send_file+
    #
    # See send_file plugin documentation for details.
    #
    # == Response Methods Added
    #
    # === +body+
    #
    # When called with an argument or block, +body+ sets the body, otherwise
    # it returns the body:
    #
    #   response.body      # => []
    #   response.body('b') # set body to 'b'
    #   response.body{'b'} # set body to 'b', but don't call until body is needed
    #
    # === +body=+
    #
    # +body+ sets the body to the given value:
    #
    #   response.body = 'v'
    #
    # This method is not delegated to the scope of the route block,
    # call +body+ with an argument to set the value.
    #
    # === +status++++
    #
    # When called with an argument, +status+ sets the status, otherwise
    # it returns the status:
    #
    #   response.status      # => 200
    #   response.status(301) # sets status to 301
    #
    # === +headers+
    #
    # When called with an argument, +headers+ merges the given headers
    # into the current headers, otherwise it returns the headers:
    #
    #   response.headers['Foo'] = 'Bar'
    #   response.headers('Foo' => 'Bar')
    #
    # === +mime_type+
    #
    # +response.mime_type+ calls the Roda class method to get the mime_type.
    #
    # === +content_type+
    #
    # When called with an argument, +content_type+ sets the Content-Type
    # based on the argument, otherwise it returns the Content-Type.
    #
    #   content_type             # => 'text/html'
    #   content_type 'csv'       # set Content-Type to 'text/csv'
    #   content_type :csv        # set Content-Type to 'text/csv'
    #   content_type '.csv'      # set Content-Type to 'text/csv'
    #   content_type 'text/csv'  # set Content-Type to 'text/csv'
    #
    # Keyword arguments:
    #
    # +charset+ :: Set the charset for the mime type to the given charset, if the charset is
    #              not already set in the mime type.
    # +default+ :: Uses the given type if the mime type is not known.  If this argument is not
    #              used and the mime type is not known, an exception will be raised.
    #
    # === +attachment+
    #
    # See response_attachment plugin for details.
    #
    # === status predicates
    #
    # This adds the following predicate methods for checking the status:
    #
    #   response.informational?  # 100-199
    #   response.success?        # 200-299
    #   response.redirect?       # 300-399
    #   response.client_error?   # 400-499
    #   response.not_found?      # 404
    #   response.server_error?   # 500-599
    #
    # If the status has not yet been set for the response, these will
    # return +nil+.
    #
    # == License
    #
    # The implementation was originally taken from Sinatra,
    # which is also released under the MIT License:
    #
    # Copyright (c) 2007, 2008, 2009 Blake Mizerany
    # Copyright (c) 2010, 2011, 2012, 2013, 2014 Konstantin Haase
    # 
    # Permission is hereby granted, free of charge, to any person
    # obtaining a copy of this software and associated documentation
    # files (the "Software"), to deal in the Software without
    # restriction, including without limitation the rights to use,
    # copy, modify, merge, publish, distribute, sublicense, and/or sell
    # copies of the Software, and to permit persons to whom the
    # Software is furnished to do so, subject to the following
    # conditions:
    # 
    # The above copyright notice and this permission notice shall be
    # included in all copies or substantial portions of the Software.
    # 
    # THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
    # EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES
    # OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
    # NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT
    # HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY,
    # WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
    # FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR
    # OTHER DEALINGS IN THE SOFTWARE.
    module SinatraHelpers
      def self.load_dependencies(app, _opts = nil)
        app.plugin :status_303
        app.plugin :send_file
      end

      def self.configure(app, opts=(no_positional_opts = true; OPTS),
          delegate: opts[:delegate],
          absolute_redirects: nil,
          prefixed_redirects: nil,
          **kw)
        RodaPlugins.check_keywords("the sinatra_helpers plugin", no_positional_opts, opts, kw)

        app.send(:include, DelegateMethods) unless delegate == false
        app.opts[:absolute_redirects] = absolute_redirects unless absolute_redirects.nil?
        app.opts[:prefixed_redirects] = prefixed_redirects unless prefixed_redirects.nil?
      end

      # Class used when the response body is set explicitly, instead
      # of using Roda's default body array and +response.write+ to
      # write to it.
      class DelayedBody
        # Save the block that will return the body, it won't be
        # called until the body is needed.
        def initialize(&block)
          @block = block
          @value = nil
        end

        # If the body is a String, yield it, otherwise yield each string
        # returned by calling each on the body.
        def each
          v = value
          if v.is_a?(String)
            yield v
          else
            v.each{|s| yield s}
          end
        end

        # Assume that if the body has been set directly that it is
        # never empty.
        def empty?
          false
        end

        # Return the body as a single string, mostly useful during testing.
        def join
          a = []
          each{|s| a << s}
          a.join
        end

        # Calculate the length for the body.
        def length
          length = 0
          each{|s| length += s.bytesize}
          length
        end

        private

        # Cache the body returned by the block.  This way the block won't
        # be called multiple times.
        def value
          @value ||= @block.call
        end
      end

      module ClassMethods
        RodaPlugins.opt_attr_reader(self, :absolute_redirects, name: :absolute_redirects?)
        RodaPlugins.opt_attr_reader(self, :prefixed_redirects, name: :prefixed_redirects?)

        # If a type and value are given, set the value in Rack's MIME registry.
        # If only a type is given, lookup the type in Rack's MIME registry and
        # return it.
        def mime_type(type=nil || (return), value = nil)
          type = type.to_s
          return type if type.include?('/')

          type = ".#{type}" unless type.start_with?(".")

          if value
            Rack::Mime::MIME_TYPES[type] = value
          else
            Rack::Mime.mime_type(type, nil)
          end
        end
      end

      module RequestMethods
        # Alias for referrer
        def back
          referrer
        end

        # Halt processing and return the error status provided with the given code and
        # optional body.
        # If a single argument is given and it is not an integer, consider it the body
        # and use a 500 status code.
        def error(code=500, body = nil)
          unless code.is_a?(Integer)
            body = code
            code = 500
          end

          response.status = code
          response.body = body if body
          halt
        end

        # Halt processing and return a 404 response with an optional body.
        def not_found(body = nil)
          error(404, body)
        end

        # Consider the +absolute_redirects+ or +prefixed_redirects+ plugin arguments when
        # building the path to redirect to.
        # and update the path.
        def redirect(path=(no_add_script_name = true; default_redirect_path), status=default_redirect_status)
          absolute_redirects = roda_class.absolute_redirects?
          prefixed_redirects = no_add_script_name ? false : roda_class.prefixed_redirects?
          path = uri(path, absolute_redirects, prefixed_redirects) if absolute_redirects || prefixed_redirects
          super(path, status)
        end

        # Backwards compatibility for callers of r.send_file.
        def send_file(*a)
          scope.send_file(*a)
        end
        ruby2_keywords(:send_file) if respond_to?(:ruby2_keywords, true) # simplecov:disable

        # Generates the absolute URI for a given path in the app.
        # Takes Rack routers and reverse proxies into account.
        def uri(addr = nil, absolute = true, add_script_name = true)
          addr = addr.to_s if addr
          # RODA4: use match?
          return addr if addr =~ /\A[A-z][A-z0-9\+\.\-]*:/
          uri = if absolute
            ssl = ssl?
            # RODA4: Stop checking HTTP_X_FORWARDED_HOST
            h = if @env.has_key?("HTTP_X_FORWARDED_HOST") || port != (ssl ? 443 : 80)
              host_with_port
            else
              host
            end
            ["http#{'s' if ssl}://#{h}"]
          else
            ['']
          end
          uri << script_name.to_s if add_script_name
          uri << (addr || path_info)
          File.join(uri)
        end
        alias url uri
        alias to uri
      end

      module ResponseMethods
        # Set or retrieve the response status code.
        def status(value = nil || (return @status))
          @status = value
        end

        # Set or retrieve the response body. When a block is given,
        # evaluation is deferred until the body is needed.
        def body(value = (return @body unless defined?(yield); nil), &block)
          if block
            @body = DelayedBody.new(&block)
          else
            self.body = value
          end
        end

        # Set the body to the given value.
        def body=(body)
          @body = DelayedBody.new{body}
        end

        # If the body is a DelayedBody, set the appropriate length for it.
        def finish
          @length = @body.length if @body.is_a?(DelayedBody) && !@headers[RodaResponseHeaders::CONTENT_LENGTH]
          super
        end

        # Set multiple response headers with Hash, or return the headers if no
        # argument is given.
        def headers(hash = nil || (return @headers))
          @headers.merge!(hash)
        end

        # Look up a media type by file extension in Rack's mime registry.
        def mime_type(type)
          roda_class.mime_type(type)
        end

        # Set the Content-Type of the response body given a media type or file
        # extension.  See plugin documentation for options.
        def content_type(type = nil || (return @headers[RodaResponseHeaders::CONTENT_TYPE]), opts = OPTS)
          unless (mime_type = mime_type(type) || opts[:default])
            raise RodaError, "Unknown media type: #{type}"
          end

          unless opts.empty?
            opts.each do |key, val|
              next if key == :default || (key == :charset && mime_type.include?('charset'))
              val = val.inspect if val =~ /[";,]/
              mime_type += "#{mime_type.include?(';') ? ', ' : ';'}#{key}=#{val}"
            end
          end

          @headers[RodaResponseHeaders::CONTENT_TYPE] = mime_type
        end

        # Whether or not the status is set to 1xx. Returns nil if status not yet set.
        def informational?
          @status.between?(100, 199) if @status
        end

        # Whether or not the status is set to 2xx. Returns nil if status not yet set.
        def success?
          @status.between?(200, 299) if @status
        end

        # Whether or not the status is set to 3xx. Returns nil if status not yet set.
        def redirect?
          @status.between?(300, 399) if @status
        end

        # Whether or not the status is set to 4xx. Returns nil if status not yet set.
        def client_error?
          @status.between?(400, 499) if @status
        end

        # Whether or not the status is set to 5xx. Returns nil if status not yet set.
        def server_error?
          @status.between?(500, 599) if @status
        end

        # Whether or not the status is set to 404. Returns nil if status not yet set.
        def not_found?
          @status == 404 if @status
        end
      end

      module DelegateMethods
        [:logger, :back].each do |meth|
          define_method(meth){@_request.public_send(meth)}
        end
        [:redirect, :uri, :url, :to, :error, :not_found].each do |meth|
          define_method(meth){|*v, &block| @_request.public_send(meth, *v, &block)}
        end

        [:informational?, :success?, :redirect?, :client_error?, :server_error?, :not_found?].each do |meth|
          define_method(meth){@_response.public_send(meth)}
        end
        [:status, :body, :headers, :mime_type, :content_type, :attachment].each do |meth|
          define_method(meth){|*v, &block| @_response.public_send(meth, *v, &block)}
        end
      end
    end

    register_plugin(:sinatra_helpers, SinatraHelpers)
  end
end

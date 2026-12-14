# frozen-string-literal: true

require 'set'

class Roda
  module RodaPlugins
    # The request_headers plugin provides access to HTTP headers sent in the
    # request in a more natural way than directly accessing the +env+ hash.
    #
    # In practise this means you don't need to uppercase, convert dashes
    # to underscores, or add a HTTP_ prefix.
    #
    # For example, to access a header called X-My-Header you
    # would previously need to do:
    #
    #   r.env['HTTP_X_MY_HEADER']
    #
    # But with this plugin you can now say:
    #
    #   r.headers['X-My-Header']
    #   # or
    #   r.headers['x-my-header']
    #
    # Example:
    #
    #   plugin :request_headers
    module RequestHeaders
      REQUEST_INSTANCE_VARIABLES = [:@request_headers].freeze

      module RequestMethods
        # Provide access to the request headers while normalizing indexes.
        def headers
          @request_headers ||= Headers.new(@env)
        end
      end

      class Headers
        # Set of environment variable names that don't need HTTP_ prepended to them.
        CGI_VARIABLES = Set.new(%w'
          AUTH_TYPE
          CONTENT_LENGTH
          CONTENT_TYPE
          GATEWAY_INTERFACE
          HTTPS
          PATH_INFO
          PATH_TRANSLATED
          QUERY_STRING
          REMOTE_ADDR
          REMOTE_HOST
          REMOTE_IDENT
          REMOTE_USER
          REQUEST_METHOD
          SCRIPT_NAME
          SERVER_NAME
          SERVER_PORT
          SERVER_PROTOCOL
          SERVER_SOFTWARE
        ').freeze
        CGI_VARIABLES_ = CGI_VARIABLES
        private_constant :CGI_VARIABLES
        RodaPlugins.deprecate_constant(self, :CGI_VARIABLES)

        def initialize(env)
          @env = env
        end

        # Returns the value for the given key mapped to @env
        def [](key)
          @env[env_name(key)]
        end

        private

        # Convert a HTTP header name into an environment variable name
        def env_name(key)
          key = key.to_s.upcase
          key.tr!('-', '_')
          if CGI_VARIABLES_.include?(key)
            case key
            when "CONTENT_LENGTH", "CONTENT_TYPE"
              # nothing
            else
              RodaPlugins.warn("Attempt to access CGI variable instead of HTTP header value: #{key.inspect}. In Roda 4, behavior will change to accessing HTTP header value. Switch to using env[#{key.inspect}].", uplevel: 2)
            end

            key
          else
            'HTTP_' + key
          end
        end
      end
    end

    register_plugin(:request_headers, RequestHeaders)
  end
end

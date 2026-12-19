# frozen-string-literal: true

#
class Roda
  module RodaPlugins
    # The unescape_path plugin decodes a URL-encoded path before routing.
    #
    #   plugin :unescape_path
    #
    #   route do |r|
    #     # Assume /b/a URL encoded at %2f%62%2f%61
    #     r.on :x, /(.)/ do |*x|
    #       # x => ['b', 'a']
    #     end
    #   end
    #
    # Note that this opens up additional ways for attackers to encode
    # paths, and allows paths to contain multibyte characters. You should
    # only use this plugin if you are sure that you will need it.
    module UnescapePath
      module RequestMethods
        # Make sure the matched path calculation handles the unescaping
        # of the remaining path.
        def matched_path
          e = @env
          _unescape_path(e["SCRIPT_NAME"] + e["PATH_INFO"]).chomp(@remaining_path)
        end

        private

        # Unescape the path.
        def _remaining_path(env)
          _unescape_path(super)
        end

        if RUBY_VERSION >= "4.0"
          require "cgi/escape"

          # Use CGI.unescapeURIComponent, which unescapes percent encoding
          # but not +.
          def _unescape_path(path)
           CGI.unescapeURIComponent(path)
          end
        # simplecov:disable
        else
          require 'rack/utils'

          # Rack::Utils.unescape decodes + as a space, which is only
          # correct for form data, so escape + first to keep it.
          def _unescape_path(path)
            Rack::Utils.unescape(path.gsub('+', '%2B'))
          end
        # simplecov:enable
        end
      end
    end

    register_plugin(:unescape_path, UnescapePath)
  end
end

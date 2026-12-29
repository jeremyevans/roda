# frozen-string-literal: true

#
class Roda
  module RodaPlugins
    # The bearer_token plugin adds an +r.bearer_token+ method for retrieving
    # a bearer token from the +Authorization+ HTTP header. Bearer tokens will
    # in the authorization header will be recognized as long as they start
    # with the case insensitive string "bearer", followed by one or more
    # spaces and a token without spaces.
    module BearerToken
      # simplecov:disable
      METHOD = RUBY_VERSION >= "2.4" ? :match? : :match
      # JRuby 10.1 does not support an Argument for String#strip!
      USE_STRIP = RUBY_VERSION >= "4.0" && RUBY_ENGINE != "jruby"
      private_constant :USE_STRIP
      # simplecov:enable

      module RequestMethods
        # Return the bearer token for the request if there is one in the
        # authorization HTTP header.
        def bearer_token
          if (auth = @env["HTTP_AUTHORIZATION"]) && /\Abearer /i.send(METHOD, auth)
            token = auth[7, 100000000]
            if USE_STRIP
              token.strip!(" ")
            # simplecov:disable
            else
              token.sub!(/\A +/, "")
              token.sub!(/(?<! ) +\z/, "")
            # simplecov:enable
            end
            token unless /\s/.send(METHOD, token)
          end
        end
      end
    end

    register_plugin(:bearer_token, BearerToken)
  end
end

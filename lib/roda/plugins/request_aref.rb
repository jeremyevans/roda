# frozen-string-literal: true

Roda::RodaPlugins.warn("The request_aref plugin is deprecated and will be removed in Roda 4.", uplevel: 5)

#
class Roda
  module RodaPlugins
    # The request_aref plugin supports the Request <tt>[]</tt> and <tt>[]=</tt> methods for
    # accessing +params+. Rack removed these methods in Rack 3.1, and usage in Roda
    # is discouraged. Users should use the typecast_params plugin instead of this
    # plugin. This plugin was mostly designed to warn or raise if the <tt>[]</tt> or
    # <tt>[]=</tt> methods were called, before Rack removed them.
    # This plugin can allow for handling calls to these methods in one of three ways:
    #
    # :allow :: Allow the method calls without a deprecation, which is the
    #           historical behavior
    # :warn :: Always issue a deprecation message by calling +warn+, not just
    #          in verbose mode.
    # :raise :: Raise an error if either method is called
    module RequestAref
      # Make #[] and #[]= methods work as configured by aliasing the appropriate
      # request_a(ref|set)_* methods to them.
      def self.configure(app, setting)
        case setting
        when :allow, :raise, :warn
          app::RodaRequest.class_exec do
            alias_method(:[],  :"request_aref_#{setting}")
            alias_method(:[]=, :"request_aset_#{setting}")
            public :[], :[]=
          end
        else
          raise RodaError, "Unsupport request_aref plugin setting: #{setting.inspect}"
        end
      end

      # Exception class raised when #[] or #[]= are called when the
      # :raise setting is used.
      class Error < RodaError
      end

      module RequestMethods
        private

        # Allow #[] calls
        def request_aref_allow(k)
          params[k.to_s]
        end

        # Always warn on #[] calls
        def request_aref_warn(k)
          warn("#{self.class}#[] is deprecated, use #params.[] instead")
          params[k.to_s]
        end

        # Raise error on #[] calls
        def request_aref_raise(k)
          raise Error, "#{self.class}#[] has been removed, use #params.[] instead"
        end

        # Allow #[]= calls
        def request_aset_allow(k, v)
          params[k.to_s] = v
        end

        # Always warn on #[]= calls
        def request_aset_warn(k, v)
          warn("#{self.class}#[]= is deprecated, use #params.[]= instead")
          params[k.to_s] = v
        end

        # Raise error on #[]= calls
        def request_aset_raise(k, v)
          raise Error, "#{self.class}#[]= has been removed, use #params.[]= instead"
        end
      end
    end

    register_plugin(:request_aref, RequestAref)
  end
end

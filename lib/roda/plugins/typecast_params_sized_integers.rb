# frozen-string-literal: true

#
class Roda
  module RodaPlugins
    # The typecast_params_sized_integers plugin adds sized integer conversion
    # methods to typecast_params:
    #
    # * +int8+, +uint8+, +pos_int8+, +pos_uint8+, +Integer8+, +Integeru8+
    # * +int16+, +uint16+, +pos_int16+, +pos_uint16+, +Integer16+, +Integeru16+
    # * +int32+, +uint32+, +pos_int32+, +pos_uint32+, +Integer32+, +Integeru32+
    # * +int64+, +uint64+, +pos_int64+, +pos_uint64+, +Integer64+, +Integeru64+
    #
    # The <tt>int*</tt>, <tt>pos_int*</tt>, and <tt>Integer*</tt> methods operate the same as the
    # standard +int+, +pos_int+, and +Integer+ methods in typecast_params,
    # except that they will only handle parameter values in the given
    # range for the signed integer type.  The <tt>uint*</tt>, <tt>pos_int*</tt>, and
    # <tt>Integeru*</tt> methods are similar to the <tt>int*</tt>, <tt>pos_int*</tt>, and
    # <tt>Integer*</tt> methods, except they use the range of the unsigned
    # integer type instead of the range of the signed integer type.
    #
    # Here are the signed and unsigned integer type ranges:
    # 8 :: [-128, 127], [0, 255]
    # 16 :: [-32768, 32767], [0, 65535]
    # 32 :: [-2147483648, 2147483647], [0, 4294967295]
    # 64 :: [-9223372036854775808, 9223372036854775807], [0, 18446744073709551615]
    #
    # To only create methods for certain integer sizes, you can pass a
    # +sizes+ argument when loading the plugin, and it will only create
    # methods for the sizes you specify. You can also specify the +methods+
    # argument, to specify the methods to add (defaults to
    # <tt>%i[int uint pos_int pos_uint Integer Integeru]</tt>).
    #
    # You can provide a +default_size+ argument when loading the plugin,
    # in which case the int, uint, pos_int, pos_uint, Integer, and Integeru,
    # typecast_params conversion methods will be aliases to the conversion
    # methods for the given sized type:
    #
    #  plugin :typecast_params_sized_integers, default_size: 64
    #
    #  route do |r|
    #    # Returns nil unless param.to_i > 0 && param.to_i <= 9223372036854775807
    #    typecast_params.pos_int('param_name')
    #  end
    module TypecastParamsSizedIntegers
      def self.load_dependencies(app, opts=OPTS)
        app.plugin :typecast_params
      end

      def self.configure(app, opts=(no_positional_opts = true; OPTS),
          sizes: opts.fetch(:sizes){[8, 16, 32, 64].freeze},
          default_size: opts[:default_size],
          methods: %i[int uint pos_int pos_uint Integer Integeru].freeze,
          **kw)
        RodaPlugins.check_keywords("the typecast_params_sized_integers plugin", no_positional_opts, opts, kw)

        app.plugin :typecast_params do
          sizes.each do |i|
            min_signed = -(2**(i-1))
            max_signed = 2**(i-1)-1
            max_unsigned = 2**i-1

            handle_type(:"int#{i}", :max_input_bytesize=>100, :invalid_value_message=>"empty string, non-integer, or too-large integer provided for parameter") do |v|
              if (v = base_convert_int(v)) && v >= min_signed && v <= max_signed
                v
              end
            end if methods.include?(:int) && !method_defined?(:"int#{i}")

            handle_type(:"uint#{i}", :max_input_bytesize=>100, :invalid_value_message=>"empty string, non-integer, negative integer, or too-large integer provided for parameter") do |v|
              if (v = base_convert_int(v)) && v >= 0 && v <= max_unsigned
                v
              end
            end if methods.include?(:uint) && !method_defined?(:"uint#{i}")

            handle_type(:"pos_int#{i}", :max_input_bytesize=>100, :invalid_value_message=>"empty string, non-integer, non-positive integer, or too-large integer provided for parameter") do |v|
              if (v = base_convert_int(v)) && v > 0 && v <= max_signed
                v
              end
            end if methods.include?(:pos_int) && !method_defined?(:"pos_int#{i}")

            handle_type(:"pos_uint#{i}", :max_input_bytesize=>100, :invalid_value_message=>"empty string, non-integer, non-positive integer, or too-large integer provided for parameter") do |v|
              if (v = base_convert_int(v)) && v > 0 && v <= max_unsigned
                v
              end
            end if methods.include?(:pos_uint) && !method_defined?(:"pos_uint#{i}")

            handle_type(:"Integer#{i}", :max_input_bytesize=>100, :invalid_value_message=>"empty string, non-integer, or too-large integer provided for parameter") do |v|
              if (v = base_convert_Integer(v)) && v >= min_signed && v <= max_signed
                v
              end
            end if methods.include?(:Integer) && !method_defined?(:"Integer#{i}")

            handle_type(:"Integeru#{i}", :max_input_bytesize=>100, :invalid_value_message=>"empty string, non-integer, negative integer, or too-large integer provided for parameter") do |v|
              if (v = base_convert_Integer(v)) && v >= 0 && v <= max_unsigned
                v
              end
            end if methods.include?(:Integeru) && !method_defined?(:"Integeru#{i}")
          end
        end

        if default_size
          app::TypecastParams.class_exec do
            meths = ['', 'convert_', '_convert_array_', '_max_input_bytesize_for_', '_invalid_value_message_for_'].freeze
            methods.each do |type|
              meths.each do |prefix|
                alias_method :"#{prefix}#{type}", :"#{prefix}#{type}#{default_size}"
              end
              alias_method :"#{type}!", :"#{type}#{default_size}!"
            end
          end
        end
      end
    end

    register_plugin(:typecast_params_sized_integers, TypecastParamsSizedIntegers)
  end
end

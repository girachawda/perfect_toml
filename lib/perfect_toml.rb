# MIT License
#
# Copyright (c) 2022 Yusuke Endoh
#
# Permission is hereby granted, free of charge, to any person obtaining a copy
# of this software and associated documentation files (the "Software"), to deal
# in the Software without restriction, including without limitation the rights
# to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
# copies of the Software, and to permit persons to whom the Software is
# furnished to do so, subject to the following conditions:
#
# The above copyright notice and this permission notice shall be included in all
# copies or substantial portions of the Software.
#
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
# IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
# FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
# AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
# LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
# OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
# SOFTWARE.

module PerfectTOML
  VERSION = "0.9.1"

  class LocalDateTimeBase
    def to_inline_toml
      to_s
    end

    def inspect
      "#<#{ self.class } #{ to_s }>"
    end

    def pretty_print(q)
      q.text inspect
    end

    def ==(other)
      self.class == other.class &&
        [:year, :month, :day, :hour, :min, :sec].all? do |key|
          !respond_to?(key) || (send(key) == other.send(key))
        end
    end

    include Comparable

    def <=>(other)
      return nil if self.class != other.class
      [:year, :month, :day, :hour, :min, :sec].each do |key|
        next unless respond_to?(key)
        cmp = send(key) <=> other.send(key)
        return cmp if cmp != 0
      end
      return 0
    end
  end

  # Represents TOML's Local Date-Time
  #
  # See https://toml.io/en/v1.0.0#local-date-time
  class LocalDateTime < LocalDateTimeBase
    def initialize(*args)
      @date = args[0].is_a?(LocalDate) ? args.shift : LocalDate.new(args.shift, args.shift, args.shift)
      @time = args[0].is_a?(LocalTime) ? args.shift : LocalTime.new(args.shift, args.shift, args.shift)
      raise ArgumentError, "wrong number of arguments" unless args.empty?
    end

    def year = @date.year
    def month = @date.month
    def day = @date.day
    def hour = @time.hour
    def min = @time.min
    def sec = @time.sec

    # Converts to a Time object with the local timezone.
    #
    #   ldt = PerfectTOML::LocalDateTime.new(1970, 1, 1, 2, 3, 4)
    #   ldt.to_time #=> 1970-01-01 02:03:04 +0900
    #
    # You can specify timezone by passing an argument.
    #
    #   ldt.to_time("UTC")    #=> 1970-01-01 02:03:04 UTC
    #   ldt.to_time("+00:00") #=> 1970-01-01 02:03:04 +0000
    def to_time(zone = nil)
      Time.new(@date.year, @date.month, @date.day, @time.hour, @time.min, @time.sec, zone)
    end

    # Returns a string representation in RFC 3339 format
    #
    #   ldt = PerfectTOML::LocalDateTime.new(1970, 1, 1, 2, 3, 4)
    #   ldt.to_s #=> 1970-01-01T02:03:04
    def to_s
      "#{ @date }T#{ @time }"
    end
  end

  # Represents TOML's Local Date
  #
  # See https://toml.io/en/v1.0.0#local-date
  class LocalDate < LocalDateTimeBase
    DAYS_IN_MONTH = [31, nil, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]

    def initialize(year, month, day)
      @year = year.to_i
      @month = month.to_i
      raise ArgumentError, "month must be in 1..12" unless 1 <= @month && @month <= 12
      @day = day.to_i
      max_day = DAYS_IN_MONTH[@month - 1] || (@year % 4 == 0 && (@year % 100 != 0 || @year % 400 == 0) ? 29 : 28)
      raise ArgumentError, "day must be in 1..#{ max_day }" unless 1 <= @day && @day <= max_day
    end

    attr_reader :year, :month, :day

    # Converts to a Time object with the local timezone.
    # Its time will be 00:00:00.
    #
    #   ld = PerfectTOML::LocalDate.new(1970, 1, 1)
    #   ld.to_time #=> 1970-01-01 00:00:00 +0900
    #
    # You can specify timezone by passing an argument.
    #
    #   ld.to_time("UTC")    #=> 1970-01-01 00:00:00 UTC
    #   ld.to_time("+00:00") #=> 1970-01-01 00:00:00 +0000
    def to_time(zone = nil)
      Time.new(@year, @month, @day, 0, 0, 0, zone)
    end

    # Returns a string representation in RFC 3339 format
    #
    #   ld = PerfectTOML::LocalDate.new(1970, 1, 1)
    #   ld.to_s #=> 1970-01-01
    def to_s
      "%04d-%02d-%02d" % [@year, @month, @day]
    end
  end

  # Represents TOML's Local Time
  #
  # See https://toml.io/en/v1.0.0#local-time
  class LocalTime < LocalDateTimeBase
    def initialize(hour, min, sec)
      @hour = hour.to_i
      raise ArgumentError, "hour must be in 0..23" unless 0 <= @hour && @hour <= 23
      @min = min.to_i
      raise ArgumentError, "min must be in 0..59" unless 0 <= @min && @min <= 59
      @sec = Numeric === sec ? sec : sec.include?(".") ? Rational(sec) : sec.to_i
      raise ArgumentError, "sec must be in 0..60" unless 0 <= @sec && @sec <= 60
    end

    attr_reader :hour, :min, :sec

    # Converts to a Time object with the local timezone.
    # You need to specify year, month, and day.
    #
    #   ld = PerfectTOML::LocalTime.new(2, 3, 4)
    #   ld.to_time(1970, 1, 1) #=> 1970-01-01 02:03:04 +0900
    #
    # You can specify timezone by passing the fourth argument.
    #
    #   ld.to_time(1970, 1, 1, "UTC")    #=> 1970-01-01 02:03:04 UTC
    #   ld.to_time(1970, 1, 1, "+00:00") #=> 1970-01-01 02:03:04 +0000
    def to_time(year, month, day, zone = nil)
      Time.new(year, month, day, @hour, @min, @sec, zone)
    end

    # Returns a string representation in RFC 3339 format
    #
    #   lt = PerfectTOML::LocalTime.new(2, 3, 4)
    #   lt.to_s #=> 02:03:04
    def to_s
      s = "%02d:%02d:%02d" % [@hour, @min, @sec]
      s << ("%11.9f" % (@sec - @sec.floor))[1..] unless Integer === @sec
      s
    end
  end

  # call-seq:
  #
  #   parse(toml_src, version: String, symbolize_names: boolean) -> Object
  #
  # Decodes a TOML string.
  #
  #   PerfectTOML.parse("key = 42")  #=> { "key" => 42 }
  #
  #   src = <<~END
  #     [foo]
  #     bar = "baz"
  #   END
  #   PerfectTOML.parse(src)  #=> { "foo" => { "bar" => "baz" } }
  #
  # The keyword `version` specifies the TOML version to parse.
  # Supported versions are "1.0.0" and "1.1.0".
  # Defaults to "1.0.0", but the default will change in future releases.
  #
  # All keys in the Hash are String by default.
  # If a keyword `symbolize_names` is specficied as truthy,
  # all keys in the Hash will be Symbols.
  #
  #   PerfectTOML.parse("key = 42", symbolize_names: true)  #=> { :key => 42 }
  #
  #   src = <<~END
  #     [foo]
  #     bar = "baz"
  #   END
  #   PerfectTOML.parse(src, symbolize_names: true)  #=> { :key => { :bar => "baz" } }
  def self.parse(toml_src, version: "1.0.0", symbolize_names: false)
    case version
    when "1.0", "1.0.0" then version = :TOML_1_0_0
    when "1.1", "1.1.0" then version = :TOML_1_1_0
    else
      raise ArgumentError, "unsupported TOML version: #{ version.inspect }"
    end
    Parser.new(toml_src, version, symbolize_names).parse
  end

  # call-seq:
  #
  #   load_file(filename, symbolize_names: boolean) -> Object
  #
  # Loads a TOML file.
  #
  #   # test.toml
  #   #   key = 42
  #   PerfectTOML.load_file("test.toml") #=> { "key" => 42 }
  #
  # See PerfectTOML.parse for options.
  def self.load_file(io, **opts)
    io = File.open(io, encoding: "UTF-8") unless IO === io

    parse(io.read, **opts)
  end

  # call-seq:
  #
  #   generate(hash, sort_keys: false, use_literal_string: false, use_multiline_string: false, use_dot: false) -> String
  #
  # Encode a Hash in TOML format.
  #
  #   PerfectTOML.generate({ key: 42 })
  #   # output:
  #   #   key = 42
  #
  # The order of hashes are respected by default.
  # If you want to sort them, you can use +sort_keys+ keyword:
  #
  #   PerfectTOML.generate({ z: 1, a: 2 })
  #   # output:
  #   #   z = 1
  #   #   a = 2
  #
  #   PerfectTOML.generate({ z: 1, a: 2 }, sort_keys: true)
  #   # output:
  #   #   a = 2
  #   #   z = 1
  #
  # By default, all strings are quoted by quotation marks.
  # If +use_literal_string+ keyword is specified as truthy,
  # it prefers a literal string quoted by single quotes:
  #
  #   PerfectTOML.generate({ a: "foo" })
  #   # output:
  #   #   a = "foo"
  #
  #   PerfectTOML.generate({ a: "foo" }, use_literal_string: true)
  #   # output:
  #   #   a = 'foo'
  #
  # Multiline strings are not used by default.
  # If +use_multiline_string+ keyword is specified as truthy,
  # it uses a multiline string if the string contains a newline.
  #
  #   PerfectTOML.generate({ a: "foo\nbar" })
  #   # output:
  #   #   a = "foo\nbar"
  #
  #   PerfectTOML.generate({ a: "foo\nbar" }, use_multiline_string: true)
  #   # output:
  #   #   a = """
  #   #   foo
  #   #   bar"
  #
  # By default, dotted keys are used only in a header.
  # If +use_dot+ keyword is specified as truthy,
  # it uses a dotted key only when a subtree does not branch.
  #
  #   PerfectTOML.generate({ a: { b: { c: { d: 42 } } } })
  #   # output:
  #   #   [a.b.c]
  #   #   d = 42
  #
  #   PerfectTOML.generate({ a: { b: { c: { d: 42 } } } }, use_dot: true)
  #   # output:
  #   #   a.b.c.d = 42
  def self.generate(hash, **opts)
    out = +""
    Generator.new(hash, out, **opts).generate
    out
  end

  # call-seq:
  #
  #   save_file(filename, hash, symbolize_names: boolean) -> Object
  #
  # Saves a Hash into a file in TOML format.
  #
  #   PerfectTOML.save_file("out.toml", { key: 42 })
  #   # out.toml
  #   #   key = 42
  #
  # See PerfectTOML.generate for options.
  def self.save_file(io, hash, **opts)
    io = File.open(io, mode: "w", encoding: "UTF-8") unless IO === io
    Generator.new(hash, io, **opts).generate
  ensure
    io.close
  end

  class ParseError < StandardError; end

  class Parser # :nodoc:
    def initialize(src, version, symbolize_names)
      @src = String.new(src)
      @pos = 0
      @symbolize_names = symbolize_names
      @root_node = @topic_node = Node.new(1, nil)

      @escape_chars = version == :TOML_1_0_0 ? ESCAPE_CHARS_1_0 : ESCAPE_CHARS
      @re_escape_code = version == :TOML_1_0_0 ?
        /\G(?:u([0-9A-Fa-f]{4})|U([0-9A-Fa-f]{8}))/ :
        /\G(?:x([0-9A-Fa-f]{2})|u([0-9A-Fa-f]{4})|U([0-9A-Fa-f]{8}))/
      @re_multiline_basic_string = version == :TOML_1_0_0 ?
        /\G[^\x00-\x08\x0b\x0c\x0e-\x1f\x7f"\\]*/ :
        /\G([^\x00-\x08\x0b-\x1f\x7f"\\]|\r\n)*/
      @re_multiline_literal_string = version == :TOML_1_0_0 ?
        /\G[^\x00-\x08\x0b\x0c\x0e-\x1f\x7f']*/ :
        /\G([^\x00-\x08\x0b-\x1f\x7f']|\r\n)*/
      @omitted_seconds = version != :TOML_1_0_0 ? "0" : nil
      @allow_newline_in_inline_table = version != :TOML_1_0_0
    end

    def parse
      # A Regexp match raises an error for a broken source or a source in an
      # ASCII-incompatible encoding.  Raise it first, because most bytes are
      # read without a Regexp.
      @src.match?(//)

      parse_toml
    end

    private

    # scanning
    #
    # The parser reads the source @src at the byte offset @pos.  A Regexp
    # passed to match, scan or skip must start with \G.

    if "".respond_to?(:byteindex)
      # Returns the MatchData of re at @pos and moves @pos to its end, or nil
      def match(re)
        return nil unless @src.byteindex(re, @pos)
        m = $~
        @pos = m.byteoffset(0)[1]
        m
      end

      # Returns the string that re matches at @pos and moves @pos to its end, or nil
      def scan(re)
        return nil unless @src.byteindex(re, @pos)
        str = $~[0]
        @pos += str.bytesize
        str
      end

      # Returns the byte offset of the first str at or after @pos, or nil
      def find(str)
        @src.byteindex(str, @pos)
      end
    else
      # String#byteindex requires Ruby 3.2
      require "strscan"

      # Returns a StringScanner, which answers #[] like MatchData
      def match(re)
        @scanner ||= StringScanner.new(@src)
        @scanner.pos = @pos
        return nil unless @scanner.skip(re)
        @pos = @scanner.pos
        @scanner
      end

      def scan(re)
        m = match(re)
        m && m[0]
      end

      # Returns nil, so that the callers take their Regexp paths
      def find(str)
        nil
      end
    end

    def skip(re)
      pos = @pos
      match(re) && @pos - pos
    end

    # Moves past the byte b if it is at @pos
    def skip_byte(b)
      @pos += 1 if @src.getbyte(@pos) == b
    end

    def eos?
      @pos >= @src.bytesize
    end

    # error handling

    def error(msg)
      prev = @src.byteslice(0, @pos)
      last_newline = prev.rindex("\n")
      bol = last_newline ? prev[0, last_newline + 1].bytesize : 0
      lineno = prev.count("\n") + 1
      column = @pos - bol + 1
      raise ParseError, "#{ msg } at line %d column %d" % [lineno, column]
    end

    def unterminated_string_error
      error "unterminated string"
    end

    def unexpected_error
      if eos?
        error "unexpected end"
      elsif str = scan(/\G[A-Za-z0-9_\-]+/)
        @pos -= str.bytesize
        error "unexpected identifier found: #{ str.dump }"
      else
        error "unexpected character found: #{ @src.byteslice(@pos, 1).dump }"
      end
    end

    def redefine_key_error(keys, dup_key)
      @pos = @keys_start_pos
      keys = (keys + [dup_key]).map {|key| Generator.escape_key(key) }.join(".")
      error "cannot redefine `#{ keys }`"
    end

    # helpers for parsing

    # The bytes of the ASCII characters that the parser reads one at a time
    TAB = 0x09; LF = 0x0a; CR = 0x0d; SPACE = 0x20
    DQUOTE = 0x22; HASH = 0x23; QUOTE = 0x27; COMMA = 0x2c; HYPHEN = 0x2d; DOT = 0x2e
    ZERO = 0x30; COLON = 0x3a; EQUAL = 0x3d; UPPER_E = 0x45; LOWER_E = 0x65
    LBRACKET = 0x5b; BACKSLASH = 0x5c; RBRACKET = 0x5d; LBRACE = 0x7b; RBRACE = 0x7d
    CONTROL_CHAR = /[\x00-\x08\x0a-\x1f\x7f]/
    LF_STR = "\n".freeze; DQUOTE_STR = "\"".freeze; QUOTE_STR = "'".freeze; BACKSLASH_STR = "\\".freeze

    # Skips (?:[\t\n ]|\r\n|comment)*
    def skip_spaces
      while true
        case @src.getbyte(@pos)
        when SPACE, TAB, LF then @pos += 1
        when CR
          return unless @src.getbyte(@pos + 1) == LF
          @pos += 2
        when HASH then skip_comment
        else
          return
        end
      end
    end

    def skip_comment
      # The common case: a comment that ends with a newline
      if eol = find(LF_STR)
        body_end = @src.getbyte(eol - 1) == CR ? eol - 1 : eol
        unless @src.byteslice(@pos, body_end - @pos).match?(CONTROL_CHAR)
          @pos = eol + 1
          return
        end
      end

      return if skip(/\G#[^\x00-\x08\x0a-\x1f\x7f]*(?:\n|\r\n|\z)/)

      skip(/\G[^\x00-\x08\x0a-\x1f\x7f]*/)
      unexpected_error
    end

    # Skips [\t ]*
    def skip_blanks
      @pos += 1 while (b = @src.getbyte(@pos)) == SPACE || b == TAB
    end

    # Skips \n or \r\n
    def skip_newline
      case @src.getbyte(@pos)
      when LF then @pos += 1
      when CR then @pos += 2 if @src.getbyte(@pos + 1) == LF
      end
    end

    def skip_rest_of_line
      skip_blanks
      case
      when @src.getbyte(@pos) == HASH then skip_comment
      when skip_newline || eos?
      else
        unexpected_error
      end
    end

    # parsing for strings

    # The characters that a backslash and a byte stand for
    ESCAPE_CHARS = {
      ?b => ?\b, ?t => ?\t, ?n => ?\n, ?f => ?\f, ?r => ?\r, ?e => ?\e, ?" => ?", ?\\ => ?\\
    }.transform_keys(&:ord)
    ESCAPE_CHARS_1_0 = ESCAPE_CHARS.except(?e.ord)

    def parse_escape_char
      if skip_byte(BACKSLASH)
        if c = @escape_chars[@src.getbyte(@pos)]
          @pos += 1
          c
        elsif m = match(@re_escape_code)
          code = (m[1] || m[2] || m[3]).hex
          begin
            code.chr("UTF-8")
          rescue RangeError
            error "invalid Unicode scalar value in string: U+%04X" % code
          end
        else
          unterminated_string_error if eos?
          error "invalid escape character in string: #{ @src.byteslice(@pos, 1).dump }"
        end
      else
        unterminated_string_error if eos?
        error "invalid character in string: #{ @src.byteslice(@pos, 1).dump }"
      end
    end

    def parse_basic_string
      str = nil

      # The common case: no control character before the closing quote.  The
      # runs between escapes are then found with String#byteindex.
      if q = find(DQUOTE_STR)
        while true
          if @src.getbyte(@pos) == BACKSLASH
            (str ||= +"") << parse_escape_char
            q = find(DQUOTE_STR) if q < @pos
            break unless q
            next
          end

          run = @src.byteslice(@pos, q - @pos)
          bs = run.byteindex(BACKSLASH_STR)
          run = run.byteslice(0, bs) if bs
          break if run.match?(CONTROL_CHAR)
          @pos += run.bytesize

          if bs
            (str ||= +"") << run
          else
            @pos += 1
            return str << run if str
            # Like the general case below, give UTF-8 for an ASCII-only string
            return run.ascii_only? ? run.force_encoding(Encoding::UTF_8) : run
          end
        end
      end

      # The general case, which also reports the errors
      str ||= +""
      while true
        str << scan(/\G[^\x00-\x08\x0a-\x1f\x7f"\\]*/)
        return str if skip_byte(DQUOTE)
        str << parse_escape_char
      end
    end

    def parse_multiline_basic_string
      skip_newline

      str = +""
      while true
        str << scan(@re_multiline_basic_string)
        delimiter = skip(/\G"{1,5}/)
        if delimiter
          str << "\"" * (delimiter % 3)
          return str if delimiter >= 3
          next
        end
        next if skip(/\G\\[\t ]*(?:\n|\r\n)(?:[\t\n ]|\r\n)*/)
        str << parse_escape_char
      end
    end

    def parse_literal_string
      # The common case: a string without control characters, taken in one slice
      if q = find(QUOTE_STR)
        str = @src.byteslice(@pos, q - @pos)
        unless str.match?(CONTROL_CHAR)
          @pos = q + 1
          return str
        end
      end

      str = scan(/\G[^\x00-\x08\x0a-\x1f\x7f']*/)
      return str if skip_byte(QUOTE)
      unterminated_string_error if eos?
      error "invalid character in string: #{ @src.byteslice(@pos, 1).dump }"
    end

    def parse_multiline_literal_string
      skip_newline

      str = +""
      while true
        str << scan(@re_multiline_literal_string)
        if delimiter = skip(/\G'{1,5}/)
          str << "'" * (delimiter % 3)
          return str if delimiter >= 3
          next
        end
        unterminated_string_error if eos?
        error "invalid character in string: #{ @src.byteslice(@pos, 1).dump }"
      end
    end

    # parsing for date/time

    def parse_datetime(m)
      date = LocalDate.new(m[1], m[2], m[3])
      if m[4]
        time = LocalTime.new(m[4], m[5], m[6] || @omitted_seconds || error("seconds field is required"))
        datetime = LocalDateTime.new(date, time)
        zone = m[7]
        datetime = datetime.to_time(zone == "z" ? "Z" : zone) if zone
        datetime
      else
        date
      end
    rescue ArgumentError
      @pos -= m[0].bytesize
      error "failed to parse date or datetime \"#{ m[0] }\""
    end

    def parse_time(m)
      LocalTime.new(m[1], m[2], m[3] || @omitted_seconds || error("seconds field is required"))
    rescue ArgumentError
      @pos -= m[0].bytesize
      error "failed to parse time \"#{ m[0] }\""
    end

    # parsing for inline array/table

    def parse_array
      ary = []
      while true
        skip_spaces
        break if skip_byte(RBRACKET)
        ary << parse_value
        skip_spaces
        next if skip_byte(COMMA)
        break if skip_byte(RBRACKET)
        unexpected_error
      end
      ary
    end

    def skip_inline_table_spaces
      if @allow_newline_in_inline_table
        skip_spaces
      else
        skip_blanks
      end
    end

    def parse_inline_table
      skip_inline_table_spaces
      if skip_byte(RBRACE)
        {}
      else
        tmp_node = Node.new(1, nil)
        while true
          @keys_start_pos = @pos
          keys = parse_keys
          skip_inline_table_spaces
          unexpected_error unless skip_byte(EQUAL)
          skip_inline_table_spaces
          define_value(tmp_node, keys)
          skip_inline_table_spaces
          skip_inline_table_spaces if comma_seen = skip_byte(COMMA)
          break if (@allow_newline_in_inline_table || !comma_seen) && skip_byte(RBRACE)
          unexpected_error unless comma_seen
        end
        tmp_node.table
      end
    end

    # parsing key and value

    # Whether each byte is in [A-Za-z0-9_\-]
    BARE_KEY_BYTES = (0..255).map {|b| b.chr.match?(/[A-Za-z0-9_\-]/) }

    def scan_bare_key
      start = @pos
      @pos += 1 while BARE_KEY_BYTES[@src.getbyte(@pos) || 0]
      @src.byteslice(start, @pos - start) if @pos > start
    end

    def parse_keys
      keys = []
      while true
        case
        when key = scan_bare_key
        when skip_byte(DQUOTE) then key = parse_basic_string
        when skip_byte(QUOTE) then key = parse_literal_string
        else
          unexpected_error
        end

        key = key.to_sym if @symbolize_names

        keys << key

        skip_blanks
        next skip_blanks if skip_byte(DOT)

        return keys
      end
    end

    def parse_value
      case @src.getbyte(@pos)
      when DQUOTE
        @pos += 1
        skip(/\G""/) ? parse_multiline_basic_string : parse_basic_string
      when QUOTE
        @pos += 1
        skip(/\G''/) ? parse_multiline_literal_string : parse_literal_string
      when LBRACKET
        @pos += 1
        parse_array
      when LBRACE
        @pos += 1
        parse_inline_table
      else
        # Each byte check skips a Regexp that cannot match
        case
        when @src.getbyte(@pos + 4) == HYPHEN && m = match(/\G(\d{4})-(\d{2})-(\d{2})(?:[tT ](\d{2}):(\d{2})(?::(\d{2}(?:\.\d+)?))?([zZ]|[-+]\d{2}:\d{2})?)?/)
          parse_datetime(m)
        when @src.getbyte(@pos + 2) == COLON && m = match(/\G(\d{2}):(\d{2})(?::(\d{2}(?:\.\d+)?))?/)
          parse_time(m)
        when @src.getbyte(@pos) == ZERO && val = scan(/\G(?:0x\h(?:_?\h)*|0o[0-7](?:_?[0-7])*|0b[01](?:_?[01])*)/)
          Integer(val)
        when val1 = scan(/\G[+\-]?(?:0|[1-9](?:_?[0-9])*)/)
          val2 = @src.getbyte(@pos) == DOT ? scan(/\G\.[0-9](?:_?[0-9])*/) : nil
          val3 = (b = @src.getbyte(@pos)) == UPPER_E || b == LOWER_E ? scan(/\G[Ee][+\-]?[0-9](?:_?[0-9])*/) : nil
          if val2 || val3
            Float(val1 + (val2 || "") + (val3 || ""))
          else
            Integer(val1)
          end
        when skip(/\Gtrue\b/)
          true
        when skip(/\Gfalse\b/)
          false
        when m = match(/\G([+\-])?(?:(inf)|(nan))\b/)
          m[2] ? m[1] == "-" ? -Float::INFINITY : Float::INFINITY : Float::NAN
        else
          unexpected_error
        end
      end
    end

    # object builder

    class Node # :nodoc:
      # This is an internal data structure to create a Ruby object from TOML.
      # A node corresponds to a table in TOML.
      #
      # There are five node types:
      #
      # 1. declared
      #
      #   Declared as a table by a dotted-key header, but not defined yet.
      #   This type may be changed to "1. defined_by_header".
      #
      #   Example 1: "a" and "a.b" of "[a.b.c]"
      #   Example 2: "a" and "a.b" of "[[a.b.c]]".
      #
      # 2. defined_by_header
      #
      #   Defined as a table by a header. This type is final.
      #
      #   Example: "a.b.c" of "[a.b.c]"
      #
      # 3. defined_by_dot
      #
      #   Defined as a table by a dotted-key value definition.
      #   This type is final.
      #
      #   Example: "a" and "a.b" of "a.b.c = val"
      #
      #   Note: we need to distinguish between defined_by_header and
      #   defined_by_dot because defined_by_dot can modify a table of
      #   defined_by_dot:
      #
      #       a.b.c=1  # define "a.b" as defined_by_dot
      #       a.b.d=2  # able to modify "a.b" (add "d" to "a.b")
      #
      #   but cannot modify a table of defined_by_header:
      #
      #       [a.b]    # define "a.b" as defined_by_header
      #       c=1
      #       [a]
      #       b.d=2    # unable to modify "a.b"
      #
      # 4. defined_as_array
      #
      #   Defined as an array of tables. This type is final, but this node
      #   may be replaced with a new element of the array. A node has a
      #   reference to the last table in the array.
      #
      #   Example: "a.b.c" of "[[a.b.c]]"
      #
      # 5. defined_as_value
      #
      #   Defined as a value. This type is final.
      #
      #   Example: "a.b.c" of "a.b.c = val"
      def initialize(type, parent)
        @type = type
        @children = {}
        @table = {}
        @parent = parent
      end

      attr_accessor :type
      attr_reader :children, :table

      Terminal = Node.new(:defined_as_value, nil)

      def path
        return [] unless @parent
        key, = @parent.children.find {|key, child| child == self }
        @parent.path + [key]
      end
    end

    def extend_node(node, key, type)
       new_node = Node.new(type, node)
       node.table[key] = new_node.table
       node.children[key] = new_node
    end

    # handle "a.b" part of "[a.b.c]" or "[[a.b.c]]"
    def declare_tables(keys)
      node = @root_node
      keys.each_with_index do |key, i|
        child_node = node.children[key]
        if child_node
          node = child_node
          redefine_key_error(keys[0, i], key) if node.type == :defined_as_value
        else
          node = extend_node(node, key, :declared)
        end
      end
      node
    end

    # handle "a.b.c" part of "[a.b.c]"
    def define_table(node, key)
      child_node = node.children[key]
      if child_node
        redefine_key_error(node.path, key) if child_node.type != :declared
        child_node.type = :defined_by_header
        child_node
      else
        extend_node(node, key, :defined_by_header)
      end
    end

    # handle "a.b.c" part of "[[a.b.c]]"
    def define_array(node, key)
      new_node = Node.new(:defined_as_array, node)
      child_node = node.children[key]
      if child_node
        redefine_key_error(node.path, key) if child_node.type != :defined_as_array
        node.table[key] << new_node.table
      else
        node.table[key] = [new_node.table]
      end
      node.children[key] = new_node
    end

    # handle "a.b.c = val"
    def define_value(node, keys)
      if keys.size >= 2
        *keys, last_key = keys
        keys.each_with_index do |key, i|
          child_node = node.children[key]
          if child_node
            redefine_key_error(node.path, key) if child_node.type != :defined_by_dot
            node = child_node
          else
            node = extend_node(node, key, :defined_by_dot)
          end
        end
      else
        last_key = keys.first
      end
      redefine_key_error(node.path, last_key) if node.children[last_key]
      node.table[last_key] = parse_value
      node.children[last_key] = Node::Terminal
    end

    def parse_toml
      while true
        skip_spaces

        break if eos?

        case skip(/\G\[\[?/)
        when 1
          @keys_start_pos = @pos - 1
          skip_blanks
          *keys, last_key = parse_keys
          unexpected_error unless skip_byte(RBRACKET)
          skip_rest_of_line
          @topic_node = define_table(declare_tables(keys), last_key)

        when 2
          @keys_start_pos = @pos - 2
          skip_blanks
          *keys, last_key = parse_keys
          unexpected_error unless skip(/\G\]\]/)
          skip_rest_of_line
          @topic_node = define_array(declare_tables(keys), last_key)

        else
          @keys_start_pos = @pos
          keys = parse_keys
          unexpected_error unless skip_byte(EQUAL)
          skip_blanks
          define_value(@topic_node, keys)
          skip_rest_of_line
        end
      end

      @root_node.table
    end
  end

  class Generator # :nodoc:
    def initialize(obj, out, sort_keys: false, use_literal_string: false, use_multiline_string: false, use_dot: false)
      @obj = obj.to_hash
      @out = out
      @first_output = true

      @sort_keys = sort_keys
      @use_literal_string = use_literal_string
      @use_multiline_string = use_multiline_string
      @use_dot = use_dot
    end

    def generate
      generate_hash(@obj, "", false)
      @out
    end

    def self.escape_key(key)
      new({}, "").send(:escape_key, key)
    end

    def self.escape_basic_string(str)
      str = str.gsub(/["\\\x00-\x08\x0a-\x1f\x7f]/) do
        c = ESCAPE_CHARS[$&]
        c ? "\\" + c : "\\u%04x" % $&.ord
      end
      "\"#{ str }\""
    end

    private

    def escape_key(key)
      key = key.to_s
      if key =~ /\A[A-Za-z0-9_\-]+\z/
        key
      else
        escape_string(key)
      end
    end

    ESCAPE_CHARS = {
      ?\b => ?b, ?\t => ?t, ?\n => ?n, ?\f => ?f, ?\r => ?r, ?" => ?", ?\\ => ?\\
    }

    def escape_multiline_string(str)
      if @use_literal_string && str =~ /\A'{0,2}(?:[^\x00-\x08\x0b\x0c\x0e-\x1f\x7f']+(?:''?|\z))*\z/
        "'''\n#{ str }'''"
      else
        str = str.gsub(/(""")|([\\\x00-\x08\x0b\x0c\x0e-\x1f\x7f])/) do
          $1 ? '\\"""' : "\\u%04x" % $2.ord
        end
        "\"\"\"\n#{ str }\"\"\""
      end
    end

    def escape_string(str)
      if @use_literal_string && str =~ /\A[^\x00-\x08\x0a-\x1f\x7f']*\z/
        "'#{ str }'"
      else
        Generator.escape_basic_string(str)
      end
    end

    def generate_hash(hash, path, array_type)
      values = []
      children = []
      dup_check = {}

      hash.each do |key, val|
        k = key.to_s
        if dup_check[k]
          raise ArgumentError, "duplicated key: %p and %p" % [dup_check[k], key]
        end
        dup_check[k] = key

        k = escape_key(k)

        tbl = Hash.try_convert(val)
        if tbl
          k2, val = dot_usable(tbl) if @use_dot
          if k2
            values << [k + "." + k2, val]
          else
            children << [:table, k, tbl]
          end
        else
          ary = Array.try_convert(val)
          ary = ary&.map do |v|
            v = Hash.try_convert(v)
            break unless v
            v
          end
          if ary && !ary.empty?
            children << [:array, k, ary]
          else
            values << [k, val]
          end
        end
      end

      if !path.empty? && (!values.empty? || hash.empty?) || array_type
        @out << "\n" unless @first_output
        if array_type
          @out << "[[" << path << "]]\n"
        else
          @out << "[" << path << "]\n"
        end
        @first_output = false
      end

      unless values.empty?
        values = values.sort if @sort_keys
        values.each do |key, val|
          @out << key << " = "
          generate_value(val)
          @out << "\n"
        end
        @first_output = false
      end

      unless children.empty?
        children = children.sort if @sort_keys
        children.each do |type, key, val|
          path2 = path.empty? ? key : path + "." + key
          if type == :table
            generate_hash(val, path2, false)
          else
            val.each do |hash|
              generate_hash(hash, path2, true)
            end
          end
        end
      end
    end

    def dot_usable(tbl)
      return nil if tbl.size != 1
      key, val = tbl.first
      case val
      when Integer, true, false, Float, Time, String
        [escape_key(key), val]
      when Hash
        path, val = dot_usable(val)
        if path
          [escape_key(key) + "." + path, val]
        else
          nil
        end
      else
        nil
      end
    end

    def generate_value(val)
      case val
      when Integer, true, false
        @out << val.to_s
      when Float
        case
        when val.infinite?
          @out << (val > 0 ? "inf" : "-inf")
        when val.nan?
          @out << "nan"
        else
          @out << val.to_s
        end
      when Time
        @out << val.strftime("%Y-%m-%dT%H:%M:%S")
        @out << val.strftime(".%N") if val != val.floor
        @out << (val.utc? ? "Z" : val.strftime("%:z"))
      when String
        if @use_multiline_string && val.include?("\n")
          @out << escape_multiline_string(val)
        else
          @out << escape_string(val)
        end
      when Array
        @out << "["
        first = true
        val.each do |v|
          @out << ", " unless first
          generate_value(v)
          first = false
        end
        @out << "]"
      when Hash
        if val.empty?
          @out << "{}"
        else
          @out << "{ "
          first = true
          val.each do |k, v|
            @out << ", " unless first
            @out << escape_key(k) << " = "
            generate_value(v)
            first = false
          end
          @out << " }"
        end
      else
        @out << val.to_inline_toml
      end
    end
  end
end

require_relative "../spec_helper"

describe "optimized_string_matchers plugin" do 
  it "should support on_branch and is_exactly match methods" do
    app(:optimized_string_matchers) do |r|
      r.on_branch "e" do
        r.is_exactly "f" do
          "ef"
        end

        "ee"
      end

      r.on_branch "a" do
        r.on_branch "b" do
          r.is_exactly "c" do
            "c"
          end

          "b"
        end

        "a"
      end

      "cc"
    end

    body.must_equal 'cc'
    body('/a').must_equal 'a'
    body('/a/').must_equal 'a'
    body('/a/b/').must_equal 'b'
    body('/a/b/c').must_equal 'c'
    body('/a/b/c/').must_equal 'b'
    body('/a/b/c/d').must_equal 'b'
    body('/e').must_equal 'ee'
    body('/eb').must_equal 'cc'
    body('/e/').must_equal 'ee'
    body('/e/f').must_equal 'ef'
    body('/e/f/').must_equal 'ee'
    body('/e/fe').must_equal 'ee'
  end

  it "should not use remaining path as response body if is_exactly does not match" do
    app(:optimized_string_matchers) do |r|
      r.on_branch "a" do
        r.is_exactly "b" do
          "b"
        end
      end

      r.is_exactly "c" do
        "c"
      end
    end

    body('/a/b').must_equal 'b'
    body('/c').must_equal 'c'
    %w'/a /a/b/ /a/b/c /a/c /c/ /c/d /d'.each do |path|
      status(path).must_equal 404
      body(path).must_equal ''
    end
  end

  it "should not use remaining path as response body when using pass plugin" do
    app(:bare) do
      plugin :optimized_string_matchers
      plugin :pass

      route do |r|
        r.is_exactly "a" do
          r.pass
        end

        r.on_branch "b" do
          r.pass
        end
      end
    end

    %w'/a /a/c /b /b/c'.each do |path|
      status(path).must_equal 404
      body(path).must_equal ''
    end
  end
end

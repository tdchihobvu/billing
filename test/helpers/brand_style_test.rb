require "test_helper"

# Each company's colours: its own colour, and its own highlight only when it sets one.
class BrandStyleTest < ActionView::TestCase
  include ApplicationHelper

  def tenant_setting(name)
    @settings[name]
  end

  test "a company without a highlight gets only its own colour" do
    @settings = { "Background Color" => "#4e73df" }
    assert_equal "--brand: #4e73df; --brand-ink: #ffffff;", brand_style
  end

  test "a company with a highlight gets it" do
    @settings = { "Background Color" => "#ab3f43", "Highlight Color" => "#f3b81b" }
    assert_includes brand_style, "--sun: #f3b81b;"
  end

  test "a bad highlight value is ignored" do
    @settings = { "Background Color" => "#4e73df", "Highlight Color" => "gold; x" }
    assert_not_includes brand_style, "--sun"
  end
end

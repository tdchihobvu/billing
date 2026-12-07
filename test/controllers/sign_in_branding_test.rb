require "test_helper"

class SignInBrandingTest < ActionDispatch::IntegrationTest
  test "sign-in page shows the company last signed in on this device" do
    sign_out :user
    get new_user_session_path
    assert_includes response.body, "--brand: #{DesignHelper::AUTH_FALLBACK_BRAND};"

    user = users(:one)
    user.update!(password: "Brand2026x", password_confirmation: "Brand2026x")
    post user_session_path, params: { user: { username: user.username, password: "Brand2026x" } }
    delete destroy_user_session_path

    get new_user_session_path
    assert_includes response.body, "--brand: #4e73df;" # tenant one's Background Color fixture
  end
end

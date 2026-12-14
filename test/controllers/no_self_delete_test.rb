require "test_helper"

# ZIMURA feedback: "Cancel my account" let any user delete their own login. It is gone.
class NoSelfDeleteTest < ActionDispatch::IntegrationTest
  test "a user cannot delete their own login" do
    user = users(:one)
    get edit_user_registration_url
    assert_not_includes response.body, "Cancel my account"

    assert_no_difference("User.count") { delete user_registration_url }
    assert User.exists?(user.id)
  end
end

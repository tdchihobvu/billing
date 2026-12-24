require "test_helper"

# "Inspector" is ZIMURA's word for field staff; a company without licensing calls the role "Cashier".
class RoleNamesTest < ActiveSupport::TestCase
  setup do
    @tenant = tenants(:one)
    Role.where(tenant_id: @tenant.id).delete_all
  end

  test "a company without licensing gets a Cashier role" do
    @tenant.system_modules.clear
    Role.ensure_defaults!(@tenant)

    assert_equal "Cashier", Role.find_by(tenant_id: @tenant.id, key: "cashier").name
    assert_no_match(/Inspector/, Role.find_by(tenant_id: @tenant.id, key: "supervisor").description)
  end

  test "a licensing company keeps Inspector" do
    @tenant.system_modules = [SystemModule.create!(name: "Licensing", description: "Licensing")]
    Role.ensure_defaults!(@tenant)

    assert_equal "Inspector", Role.find_by(tenant_id: @tenant.id, key: "cashier").name
  end
end

# Dapsoft's three main users had no role (the text "NULL"), so the role-based menu showed them almost
# nothing and nobody there could manage roles. Tendai (david) becomes Super admin; emmanuel and rodwell
# Admins. Only users without a real role are touched.
#
# The cashier role was named "Inspector", ZIMURA's word, for every company. Companies without
# licensing call it "Cashier"; a role a company renamed itself is left alone.
class FixDapsoftRolesAndCashierName < ActiveRecord::Migration[7.1]
  ROLE_KEYS = %w[superadmin admin manager finance supervisor cashier].freeze

  def up
    no_role = "(users.role IS NULL OR users.role NOT IN (#{ROLE_KEYS.map { |k| quote(k) }.join(', ')}))"
    dapsoft = "users.tenant_id IN (SELECT id FROM tenants WHERE company_name ILIKE 'Dapsoft%')"
    execute "UPDATE users SET role = 'superadmin' WHERE #{dapsoft} AND #{no_role} AND lower(username) = 'david'"
    execute "UPDATE users SET role = 'admin' WHERE #{dapsoft} AND #{no_role} AND lower(username) IN ('emmanuel', 'rodwell')"

    return unless table_exists?(:roles)

    without_licensing = "roles.tenant_id NOT IN (SELECT st.tenant_id FROM system_modules_tenants st " \
                        "JOIN system_modules m ON m.id = st.system_module_id WHERE m.name = 'Licensing')"
    execute <<~SQL
      UPDATE roles SET name = 'Cashier', description = #{quote(Role::CASHIER_DESCRIPTION)}
      WHERE key = 'cashier' AND name = 'Inspector' AND #{without_licensing}
    SQL
    execute <<~SQL
      UPDATE roles SET description = #{quote(Role::BUILT_IN['supervisor'][:description].sub('Inspectors', 'cashiers'))}
      WHERE key = 'supervisor' AND description = #{quote(Role::BUILT_IN['supervisor'][:description])} AND #{without_licensing}
    SQL
  end

  def down; end
end

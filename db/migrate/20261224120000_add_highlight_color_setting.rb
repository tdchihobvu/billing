# The gold highlight was ZIMURA's own colour, shown to every company. It is now a "Highlight Color"
# setting (Themes); companies in ZIMURA's maroon keep the gold, others get a shade of their own colour.
class AddHighlightColorSetting < ActiveRecord::Migration[7.1]
  def up
    themes = select_value("SELECT setting_category_id FROM config_keys WHERE name = 'Background Color' LIMIT 1")
    return if themes.nil?

    key = select_value("SELECT id FROM config_keys WHERE name = 'Highlight Color' LIMIT 1") ||
          exec_query("INSERT INTO config_keys (name, setting_category_id) VALUES ('Highlight Color', #{themes.to_i}) RETURNING id").rows.first.first
    execute <<~SQL
      INSERT INTO system_settings (tenant_id, config_key_id, config_value)
      SELECT s.tenant_id, #{key.to_i}, '#f3b81b'
      FROM system_settings s JOIN config_keys k ON k.id = s.config_key_id
      WHERE k.name = 'Background Color' AND lower(trim(s.config_value)) IN ('#ab3f43', '#a83a3f')
        AND NOT EXISTS (SELECT 1 FROM system_settings h WHERE h.tenant_id = s.tenant_id AND h.config_key_id = #{key.to_i})
    SQL
  end

  def down
    execute "DELETE FROM system_settings WHERE config_key_id IN (SELECT id FROM config_keys WHERE name = 'Highlight Color')"
    execute "DELETE FROM config_keys WHERE name = 'Highlight Color'"
  end
end

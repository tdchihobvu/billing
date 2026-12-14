class LicenseCategory < ApplicationRecord
  # The "Vehicle License" category is what marks an invoice as being for vehicles.
  def vehicle?
    name.to_s.match?(/vehicle/i)
  end
end

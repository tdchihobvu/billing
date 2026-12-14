class ClientSerializer < ActiveModel::Serializer
  attributes :client_account_number, :name, :business_nature, :address_1, :address_2, :location, :city, :country, :phone, :email, :contact_person,
             :branch_names, :vehicles

  # The phone shows these so an inspector sees that "Chicken Inn" is already registered, with its branches.
  def branch_names
    object.branches.select(&:active).map { |b| b.display_name.presence || b.location.presence || b.name.to_s.squish }.uniq.sort
  end

  # The client's buses, kombis and other vehicles, so a Vehicle License can be raised on the phone, offline too.
  def vehicles
    object.vehicles.select(&:active).sort_by(&:registration_number)
          .map { |v| { registration_number: v.registration_number, make_model: v.make_model.to_s } }
  end
end

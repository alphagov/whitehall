FactoryBot.define do
  factory :navigation_edition do
    navigation { FactoryBot.create(:navigation) }
    owner { FactoryBot.create(:draft_standard_edition) }
  end
end

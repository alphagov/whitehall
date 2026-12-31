require "test_helper"

class Edition::WorldLocationsTest < ActiveSupport::TestCase
  test "#destroy should also remove the relationship" do
    edition = build(:draft_publication, world_locations: [build(:world_location)])
    relation = edition.edition_world_locations.first
    edition.destroy!
    assert_not EditionWorldLocation.find_by(id: relation.id)
  end
end

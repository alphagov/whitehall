require "test_helper"

module PublishingApi
  module PayloadBuilder
    class AccessLimitationTest < ActiveSupport::TestCase
      def build_item(overrides = {})
        defaults = {
          access_limited?: true,
          publicly_visible?: false,
        }
        stub(defaults.merge(overrides))
      end

      def access_limited_result(item)
        AccessLimitation.for(item)[:access_limited]
      end

      test "it returns access limiting organisations if access limiting is set to 'organisations'" do
        organisation = build_stubbed(:organisation)
        item = build_item(
          access_limiting_organisations?: true,
          access_limiting_organisations: [organisation],
        )

        assert_equal(
          { organisations: [organisation.content_id] },
          access_limited_result(item),
        )
      end

      test "it returns an empty hash if access limiting is set to 'none'" do
        item = build_item(
          access_limited?: false,
          access_limiting_organisations?: false,
        )

        assert_equal({}, AccessLimitation.for(item))
      end

      test "returns user uids for individual access limiting" do
        user = create(:user, email: "user@example.com")
        item = build_item(
          access_limiting_individuals?: true,
          access_limiting_individuals: stub(pluck: [user.email]),
        )

        assert_equal(
          { users: [user.uid] },
          access_limited_result(item),
        )
      end

      test "returns empty array when named users resolve to no UIDs, effectively opening draft access to everyone" do
        item = build_item(
          access_limiting_individuals?: true,
          access_limiting_individuals: stub(pluck: ["unknown@example.com"]),
        )

        # Downstream systems will treat this as open access, despite the WH user's intention likely being to restrict access.
        # Model validations should prevent an empty array from being saved if the user has actively selected limitation to individuals.
        # At this point in the code, we can either send 'users: []' or not set the users at all, which will send {} for access limitation.
        # Both those options are interpreted as open access downstream, in content store and asset manager.
        # The best option is to not be opinionated about the value here at payload build time and trust that the model has defenses in place.
        assert_equal({ users: [] }, access_limited_result(item))
      end

      test "returns empty hash if not access limited" do
        item = build_item(access_limited?: false, publicly_visible?: false)

        assert_equal({}, AccessLimitation.for(item))
      end

      test "returns empty hash if publicly visible" do
        item = build_item(publicly_visible?: true)

        assert_equal({}, AccessLimitation.for(item))
      end

      test "returns empty hash if publicly visible and not access limited" do
        item = build_item(access_limited?: false, publicly_visible?: true)

        assert_equal({}, AccessLimitation.for(item))
      end
    end
  end
end

module Edition::SocialMediaAccounts
  extend ActiveSupport::Concern

  class Trait < Edition::Traits::Trait
    def process_associations_after_draft_creation(edition)
      @edition.social_media_accounts.each do |association|
        new_social_media_account = edition.social_media_accounts.build(association.attributes.except("id", "socialable_id", "socialable_type"))
        # Skip validation so that existing accounts which have since become
        # invalid (e.g. an over-long URL) don't prevent a new edition being
        # created. The publisher can correct them in the new draft.
        new_social_media_account.save!(validate: false)

        @edition.non_english_translated_locales.map(&:code).each do |locale|
          I18n.with_locale(locale) do
            new_social_media_account.assign_attributes(association.attributes.except("id", "socialable_id", "socialable_type"))
            new_social_media_account.save!(validate: false)
          end
        end
      end
    end
  end

  included do
    has_many :social_media_accounts, -> { extending(UserOrderableExtension).order(:ordering) }, as: :socialable, dependent: :destroy, autosave: true

    # `autosave` only validates new or changed accounts, so explicitly validate
    # them all in order to surface existing invalid accounts to the publisher.
    validates_associated :social_media_accounts, on: :publish

    add_trait Trait
  end

  def can_be_associated_with_social_media_accounts?
    true
  end
end

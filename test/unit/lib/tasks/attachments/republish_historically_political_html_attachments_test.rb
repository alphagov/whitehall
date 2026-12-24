require "test_helper"
require "rake"
class RepublishHistoricallyPoliticalHtmlAttachmentsRake < ActiveSupport::TestCase
  enable_publishes_to_publishing_api

  test "it republishes documents with historically political HtmlAttachments" do
    create(:government, start_date: 5.years.ago, end_date: 1.year.ago - 1.day)
    create(:government, start_date: 1.year.ago)

    published_historically_political_edition = create(
      :edition,
      :with_document,
      :published,
      first_published_at: 2.years.ago,
      political: true,
    )
    withdrawn_historically_political_edition = create(
      :edition,
      :with_document,
      :withdrawn,
      first_published_at: 2.years.ago,
      political: true,
    )
    published_political_edition = create(
      :edition,
      :with_document,
      :published,
      first_published_at: 1.month.ago,
      political: true,
    )

    published_historical_edition = create(
      :edition,
      :with_document,
      :published,
      first_published_at: 5.years.ago,
      political: false,
    )

    unpublished_historically_political_edition = create(
      :edition,
      :with_document,
      :unpublished,
      first_published_at: 5.years.ago,
      political: true,
    )

    create(:html_attachment, attachable: published_historically_political_edition)
    create(:html_attachment, attachable: withdrawn_historically_political_edition)
    create(:html_attachment, attachable: published_political_edition)
    create(:html_attachment, attachable: published_historical_edition)
    create(:html_attachment, attachable: unpublished_historically_political_edition)

    PublishingApiDocumentRepublishingJob.expects(:perform_async_in_queue).with(
      "bulk_republishing",
      published_historically_political_edition.document_id,
      true,
    )

    PublishingApiDocumentRepublishingJob.expects(:perform_async_in_queue).with(
      "bulk_republishing",
      withdrawn_historically_political_edition.document_id,
      true,
    )

    PublishingApiDocumentRepublishingJob.expects(:perform_async_in_queue).with(
      "bulk_republishing",
      published_political_edition.document_id,
      true,
    ).never

    PublishingApiDocumentRepublishingJob.expects(:perform_async_in_queue).with(
      "bulk_republishing",
      published_historical_edition.document_id,
      true,
    ).never

    PublishingApiDocumentRepublishingJob.expects(:perform_async_in_queue).with(
      "bulk_republishing",
      unpublished_historically_political_edition.document_id,
      true,
    ).never

    capture_io do
      Rake.application.invoke_task "republish_historically_political_html_attachments"
    end
  end
end

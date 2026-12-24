require "test_helper"

class PublishingApi::PolicyGroupPresenterTest < ActiveSupport::TestCase
  test 'presents a valid "working_group" content item' do
    group = create(
      :policy_group,
      name: "Government Digital Service",
      email: "group-1@example.com",
      summary: "This is some plaintext in the summary field",
      description: "This is some *Govspeak* in the description field\n\n##Heading\n\nSome more text",
    )

    public_path = "/government/groups/government-digital-service"

    expected_hash = {
      base_path: public_path,
      publishing_app: Whitehall::PublishingApp::WHITEHALL,
      rendering_app: "frontend",
      schema_name: "working_group",
      document_type: "working_group",
      title: "Government Digital Service",
      description: "This is some plaintext in the summary field", # This is deliberately the 'wrong' way around
      locale: "en",
      routes: [
        {
          path: public_path,
          type: "exact",
        },
      ],
      redirects: [],
      public_updated_at: group.updated_at,
      update_type: "major",
      details: {
        email: "group-1@example.com",
        body: "<div class=\"govspeak\"><p>This is some <em>Govspeak</em> in the description field</p>\n\n<h2 id=\"heading\">Heading</h2>\n\n<p>Some more text</p>\n</div>", # This is deliberately the 'wrong' way around
        attachments: [],
        headers: [
          {
            id: "heading",
            level: 2,
            text: "Heading",
          },
        ],
      },
    }

    presenter = PublishingApi::PolicyGroupPresenter.new(group)

    assert_equal expected_hash, presenter.content
    assert_valid_against_publisher_schema(presenter.content, "working_group")
    assert_valid_against_links_schema({ links: presenter.links }, "working_group")
  end

  test "renders attachments in the body" do
    group = build_stubbed(:policy_group, :with_file_attachment, description: "#Heading\n\n!@1\n\n##Subheading")

    presenter = PublishingApi::PolicyGroupPresenter.new(group)

    body = Nokogiri::HTML.parse(presenter.content[:details][:body])
    assert_not_nil body.at_css("section.gem-c-attachment")
    assert_match %r{#{group.attachments.first.title}}, body.at_css("section.gem-c-attachment")
  end

  test "handles empty description" do
    group = build_stubbed(:policy_group, :with_file_attachment, description: nil)
    assert_nothing_raised do
      PublishingApi::PolicyGroupPresenter.new(group).content
    end
  end
end

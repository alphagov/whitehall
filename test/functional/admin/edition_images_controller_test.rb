require "test_helper"

class Admin::EditionImagesControllerTest < ActionController::TestCase
  setup do
    image_data = File.binread(Rails.root.join("test/fixtures/minister-of-funk.960x640.jpg"))
    stub_request(:get, %r{.*/media/.*/minister-of-funk.960x640.jpg}).to_return(status: 200, body: image_data, headers: {})
  end

  view_test "GET :index renders link to upload form for single image usage" do
    login_authorised_user
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "images" => {
          "enabled" => "true",
          "usages" => {
            "header" => {
              "label" => "header",
              "kinds" => %w[topical_event_header],
              "multiple" => false,
            },
          },
        },
      },
    }))
    edition = create(:draft_standard_edition, configurable_document_type: "test_type")

    get :index, params: { edition_id: edition.id }

    assert_select "#uploaded_header_image_card a[href=\"/government/admin/editions/#{edition.id}/images/new?usage=header\"]"
  end

  view_test "GET :index page renders image for single image usage if present" do
    login_authorised_user
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "images" => {
          "enabled" => "true",
          "usages" => {
            "header" => {
              "label" => "header",
              "kinds" => %w[topical_event_header],
              "multiple" => false,
            },
          },
        },
      },
    }))
    edition = create(:draft_standard_edition, configurable_document_type: "test_type", images: [
      create(:image, usage: "header"),
    ])

    get :index, params: { edition_id: edition.id }

    assert_select "#uploaded_header_image_card img"
    assert_select "#uploaded_header_image_card a[href=\"/government/admin/editions/#{edition.id}/images/new?image_usage=header\"]", count: 0
  end

  view_test "GET :index page renders upload form and existing images for multiple image usage" do
    login_authorised_user
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "images" => {
          "enabled" => "true",
          "usages" => {
            "header" => {
              "label" => "header",
              "kinds" => %w[topical_event_header],
              "multiple" => true,
            },
          },
        },
      },
    }))
    image = create(:image, usage: "header")
    edition = create(:draft_standard_edition, configurable_document_type: "test_type", images: [image])

    get :index, params: { edition_id: edition.id }

    assert_select "#header_image_upload_form"
    assert_select "h2", text: "Uploaded header images"
    assert_select "img[src=?]", image.thumbnail
  end

  view_test "GET :index page renders upload form, embedding guidance and existing images for govspeak embed image usage" do
    login_authorised_user
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "images" => {
          "enabled" => "true",
          "usages" => {
            "govspeak_embed" => {
              "kinds" => %w[default],
              "multiple" => true,
            },
          },
        },
      },
    }))
    image = create(:image, usage: "govspeak_embed")
    edition = create(:draft_standard_edition, configurable_document_type: "test_type", images: [image])

    get :index, params: { edition_id: edition.id }

    assert_select "#govspeak_embed_image_upload_form"
    assert_select "h2", text: "Uploaded images"
    assert_select "h2", text: "Images available to use in document"
    assert_select ".govuk-inset-text", text: "Copy the image markdown code to add images to the document body."
    assert_select "img[src=?]", image.thumbnail
  end

  view_test "GET :index page renders a single usage image card alongside a multiple usage upload form and images list" do
    login_authorised_user
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "forms" => {
        "images" => {
          "fields" => {
            "test_attribute" => {
              "title" => "Test attribute",
              "block" => "default_string",
              "attribute_path" => %w[block_content test_attribute],
              "translatable" => true,
            },
          },
        },
      },
      "schema" => {
        "attributes" => {
          "test_attribute" => {
            "type" => "string",
          },
        },
      },
      "settings" => {
        "images" => {
          "enabled" => "true",
          "usages" => {
            "govspeak_embed" => {
              "kinds" => %w[default],
              "multiple" => true,
            },
            "lead" => {
              "kinds" => %w[default],
              "multiple" => false,
            },
          },
        },
      },
    }))
    embeddable_image = create(:image, usage: "govspeak_embed", image_data: build(:image_data, file: upload_fixture("images/960x640_jpeg.jpg")))
    single_usage_image = create(:image, usage: "lead", image_data: build(:image_data, file: upload_fixture("minister-of-funk.960x640.jpg")))
    edition = create(:draft_standard_edition, configurable_document_type: "test_type", images: [embeddable_image, single_usage_image])

    get :index, params: { edition_id: edition.id }

    assert_select "#uploaded_lead_image_card"
    assert_select "img[src=?]", single_usage_image.thumbnail
    assert_select "#govspeak_embed_image_upload_form"
    assert_select "h2", text: "Uploaded images"
    assert_select "img[src=?]", embeddable_image.thumbnail
  end

  view_test "GET :edit page shows image editing form" do
    login_authorised_user
    image = build(:image)
    edition = create(:draft_publication, images: [image])
    get :edit, params: { edition_id: edition.id, id: image.id }
    assert_select "form[action='#{admin_edition_image_path(edition, image)}'][method='post']"
  end

  view_test "GET :edit page shows caption field by default" do
    login_authorised_user
    image = build(:image)
    edition = create(:draft_publication, images: [image])
    get :edit, params: { edition_id: edition.id, id: image.id }
    assert_select "textarea[name='image[caption]']"
    assert_select "p.govuk-body-lead", text: "You can leave any image detail blank if you do not need it."
    assert_select "a[href='https://www.gov.uk/guidance/content-design/images']", text: "Using informative and decorative images on GOV.UK (opens in new tab)"
  end

  view_test "GET :edit page hides caption field when caption_enabled is false" do
    login_authorised_user
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "images" => {
          "enabled" => "true",
          "usages" => {
            "header" => {
              "label" => "header",
              "kinds" => %w[topical_event_header],
              "multiple" => false,
              "caption_enabled" => false,
            },
          },
        },
      },
    }))
    edition = create(:draft_standard_edition, configurable_document_type: "test_type", images: [
      create(:image, usage: "header"),
    ])

    get :edit, params: { edition_id: edition.id, id: edition.images.first.id }

    assert_select "textarea[name='image[caption]']", count: 0
    assert_select "p.govuk-body-lead", text: "You can leave any image detail blank if you do not need it.", count: 0
    assert_select "p.govuk-body", text: "Select ‘Save’ to continue."
    assert_select "a[href='https://www.gov.uk/guidance/content-design/images']", text: "Using informative and decorative images on GOV.UK (opens in new tab)", count: 0
  end

  view_test "GET: edit page shows image if all its assets are uploaded" do
    login_authorised_user
    image = build(:image)
    edition = create(:draft_publication, images: [image])

    get :edit, params: { edition_id: edition.id, id: image.id }

    assert_select "img:match('src',?)", image.image_data.url
  end

  view_test "GET: edit page shows processing label if some of the image assets haven't finished processing" do
    login_authorised_user
    image = build(:image_with_no_assets)
    edition = create(:draft_publication, images: [image])

    get :edit, params: { edition_id: edition.id, id: image.id }

    assert_select "span[class='govuk-tag govuk-tag--green']", text: "Processing", count: 1
  end

  view_test "GET edit renders data-multi-crop-outlines matching the image kind's config" do
    image = build(:image)
    edition = create(:draft_publication, images: [image])
    Whitehall.image_kinds.fetch(image.image_data.image_kind).stubs(:multi_crop_outlines).returns(true)

    get :edit, params: { edition_id: edition.id, id: image.id }

    assert_select ".app-c-image-cropper[data-multi-crop-outlines='true']"
  end

  view_test "GET edit renders data-multi-crop-outlines as false by default" do
    image = build(:image)
    edition = create(:draft_publication, images: [image])

    get :edit, params: { edition_id: edition.id, id: image.id }

    assert_select ".app-c-image-cropper[data-multi-crop-outlines='false']"
  end

  view_test "GET :new redirects for `single` usage image, if an image has already been uploaded" do
    login_authorised_user
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "images" => {
          "enabled" => "true",
          "usages" => {
            "header" => {
              "label" => "header",
              "kinds" => %w[topical_event_header],
              "multiple" => false,
            },
          },
        },
      },
    }))
    edition = create(:draft_standard_edition, configurable_document_type: "test_type", images: [
      create(:image, usage: "header"),
    ])

    get :new, params: { edition_id: edition.id, usage: "header" }

    assert_redirected_to admin_edition_images_path(edition)
  end

  view_test "POST :create redirects for `single` usage image, if an image has already been uploaded" do
    login_authorised_user
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "images" => {
          "enabled" => "true",
          "usages" => {
            "hero" => {
              "label" => "hero",
              "kinds" => %w[default topical_event_header],
              "multiple" => false,
            },
          },
        },
      },
    }))
    edition = create(:draft_standard_edition, configurable_document_type: "test_type", images: [
      create(:image, usage: "hero"),
    ])
    file = upload_fixture("hero_image_mobile_2x.png")

    post :create, params: { edition_id: edition.id, usage: "hero", image_kind: "default", images: [{ image_data_attributes: { file: } }] }

    assert_redirected_to admin_edition_images_path(edition)
  end

  test "GET :show returns JSON of edition image when assets are uploaded" do
    login_authorised_user
    image = build(:image)
    edition = create(:draft_publication, images: [image])

    get :show, params: { edition_id: edition.id, id: image.id }

    json_reponse = image.as_json(include: { image_data: { include: :assets } })
    json_reponse["image_data"]["all_assets_uploaded"] = true
    json_reponse["image_data"]["assets"] = json_reponse["image_data"]["assets"].map { |asset| asset.merge({ "url" => asset["variant"] != "original" ? image.image_data.url(asset["variant"]) : image.image_data.url }) }

    assert_equal response.body, json_reponse.to_json
  end

  test "GET :show returns JSON of edition image when assets are not uploaded" do
    login_authorised_user
    image = build(:image_with_no_assets)
    edition = create(:draft_publication, images: [image])

    get :show, params: { edition_id: edition.id, id: image.id }

    json_reponse = image.as_json(include: { image_data: { include: :assets } })
    json_reponse["image_data"]["all_assets_uploaded"] = false
    json_reponse["image_data"]["assets"] = []

    assert_equal response.body, json_reponse.to_json
  end

  test "POST :create uploads one valid 'single' usage image, and redirects to 'edit'" do
    login_authorised_user
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "images" => {
          "enabled" => "true",
          "usages" => {
            "hero" => {
              "label" => "hero",
              "kinds" => %w[default],
              "multiple" => false,
            },
          },
        },
      },
    }))
    edition = create(:draft_standard_edition)
    file = upload_fixture("hero_image_mobile_2x.png")

    ServiceListeners::AttachmentUpdater.expects(:call)

    post :create, params: { edition_id: edition.id, usage: "hero", image_kind: "default", images: [{ image_data_attributes: { file: } }] }

    assert_redirected_to edit_admin_edition_image_path(edition, edition.images.first.id)
  end

  test "POST :create upload of 'lead' image usage clears any previous image_display_option" do
    login_authorised_user
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "images" => {
          "enabled" => "true",
          "usages" => {
            "lead" => {
              "label" => "lead",
              "kinds" => %w[default],
              "multiple" => false,
            },
          },
        },
      },
    }))
    edition = create(:draft_standard_edition, image_display_option: "no_image")
    file = upload_fixture("minister-of-funk.960x640.jpg")

    ServiceListeners::AttachmentUpdater.expects(:call)

    post :create, params: { edition_id: edition.id, usage: "lead", image_kind: "default", images: [{ image_data_attributes: { file: } }] }

    assert_nil edition.reload.image_display_option
  end

  test "POST :create uploads one valid 'multiple' usage embeddable image, and redirect to 'edit'" do
    login_authorised_user
    edition = create(:draft_fatality_notice)
    file = upload_fixture("images/960x640_jpeg.jpg")

    ServiceListeners::AttachmentUpdater.expects(:call)

    post :create, params: { edition_id: edition.id, usage: "govspeak_embed", image_kind: "default", images: [{ image_data_attributes: { file: } }] }

    assert_redirected_to edit_admin_edition_image_path(edition, edition.images.first.id)
  end

  test "POST :create uploads one valid 'multiple' usage non-embeddable image, and redirects to 'edit'" do
    login_authorised_user
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "images" => {
          "enabled" => "true",
          "usages" => {
            "hero" => {
              "label" => "hero",
              "kinds" => %w[default],
              "multiple" => true,
            },
          },
        },
      },
    }))
    edition = create(:draft_standard_edition)
    file = upload_fixture("hero_image_mobile_2x.png")
    ServiceListeners::AttachmentUpdater.expects(:call)

    post :create, params: { edition_id: edition.id, usage: "hero", image_kind: "default", images: [{ image_data_attributes: { file: } }] }

    assert_redirected_to edit_admin_edition_image_path(edition, edition.images.first.id)
  end

  test "POST :create uploads many valid 'multiple' usage embeddable images, and redirects to `index`" do
    login_authorised_user
    edition = create(:draft_fatality_notice)
    files = [upload_fixture("images/960x640_jpeg.jpg"), upload_fixture("minister-of-funk.960x640.jpg")]
    ServiceListeners::AttachmentUpdater.expects(:call).twice

    post :create, params: { edition_id: edition.id, usage: "govspeak_embed", image_kind: "default", images: files.map { |file| { image_data_attributes: { file: } } } }

    assert_redirected_to admin_edition_images_path(edition)
    assert_equal "Images successfully uploaded", flash[:notice]
  end

  test "POST :create uploads many valid 'multiple' usage non-embeddable images, and redirects to `index`" do
    login_authorised_user
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "images" => {
          "enabled" => "true",
          "usages" => {
            "hero" => {
              "label" => "hero",
              "kinds" => %w[default],
              "multiple" => true,
            },
          },
        },
      },
    }))
    edition = create(:draft_standard_edition)
    # Both these images' size is valid for the default kind.
    files = [upload_fixture("hero_image_mobile_2x.png"), upload_fixture("hero_image_tablet_2x.png")]

    ServiceListeners::AttachmentUpdater.expects(:call).twice

    post :create, params: { edition_id: edition.id, usage: "hero", image_kind: "default", images: files.map { |file| { image_data_attributes: { file: } } } }

    assert_redirected_to admin_edition_images_path(edition)
    assert_equal "Images successfully uploaded", flash[:notice]
  end

  test "POST :create with no file selection redirects to the index page with no error, nor notice" do
    login_authorised_user
    edition = create(:draft_fatality_notice)

    post :create, params: { edition_id: edition.id, usage: "govspeak_embed", image_kind: "default", images: [] }

    assert_template "admin/edition_images/index"
    assert_nil flash[:notice]
    assert_nil flash[:error]
  end

  view_test "POST :create shows a validation error if one 'single' usage image is too small, using the 'new' template" do
    login_authorised_user
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "images" => {
          "enabled" => "true",
          "usages" => {
            "header" => {
              "label" => "header",
              "kinds" => %w[topical_event_header],
              "multiple" => false,
            },
          },
        },
      },
    }))
    file = upload_fixture("images/50x33_gif.gif")
    edition = create(:draft_standard_edition, configurable_document_type: "test_type")

    post :create, params: { edition_id: edition.id, usage: "header", image_kind: "topical_event_header", images: [{ image_data_attributes: { file: } }] }

    topical_event_header_kind = Whitehall.image_kinds.fetch("topical_event_header")
    assert_template "admin/edition_images/new"
    assert_select ".govuk-error-summary li", "Image \"50x33_gif.gif\" is too small. Select an image that is at least #{topical_event_header_kind.valid_width} pixels wide and at least #{topical_event_header_kind.valid_height} pixels tall."
  end

  view_test "POST :create shows a validation error if one 'single' usage image has a duplicated filename, using the 'new' template" do
    login_authorised_user
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "images" => {
          "enabled" => "true",
          "usages" => {
            "header" => {
              "label" => "header",
              "kinds" => %w[topical_event_header],
              "multiple" => false,
            },
            "logo" => {
              "label" => "logo",
              "kinds" => %w[topical_event_logo],
              "multiple" => false,
            },
          },
        },
      },
    }))
    file = upload_fixture("images/1536x1024_jpeg.jpg")
    image = create(:image, usage: "header", image_data: build(:image_data, image_kind: "topical_event_header", file:))
    edition = create(:draft_standard_edition, configurable_document_type: "test_type", images: [image])

    post :create, params: { edition_id: edition.id, usage: "logo", image_kind: "topical_event_logo", images: [{ image_data_attributes: { file: } }] }

    assert_template "admin/edition_images/new"
    assert_select ".govuk-error-summary li", "Image \"1536x1024_jpeg.jpg\" is not unique. All your file names must be different. Do not use special characters to create another version of the same file name."
  end

  view_test "POST :create shows a validation error if one 'multiple' usage embeddable image is too small, using the 'index' template" do
    login_authorised_user
    edition = create(:draft_fatality_notice)
    file = upload_fixture("images/50x33_gif.gif")

    post :create, params: { edition_id: edition.id, usage: "govspeak_embed", image_kind: "default", images: [{ image_data_attributes: { file: } }] }

    default_kind = Whitehall.image_kinds.fetch("default")
    assert_template "admin/edition_images/index"
    assert_select ".govuk-error-summary li", "Image \"50x33_gif.gif\" is too small. Select an image that is at least #{default_kind.valid_width} pixels wide and at least #{default_kind.valid_height} pixels tall."
  end

  view_test "POST :create shows a validation error if one 'multiple' usage embeddable image has a duplicated filename, using the 'index' template" do
    login_authorised_user
    edition = create(:draft_fatality_notice)
    file = upload_fixture("images/960x640_gif.gif")
    create(:image, edition:, image_data: build(:image_data, file:))

    post :create, params: { edition_id: edition.id, usage: "govspeak_embed", image_kind: "default", images: [{ image_data_attributes: { file: } }] }

    assert_template "admin/edition_images/index"
    assert_select ".govuk-error-summary li", "Image \"960x640_gif.gif\" is not unique. All your file names must be different. Do not use special characters to create another version of the same file name."
  end

  view_test "POST :create shows a validation error if one 'multiple' usage non-embeddable image is too small, using the 'index' template" do
    login_authorised_user
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "images" => {
          "enabled" => "true",
          "usages" => {
            "hero" => {
              "label" => "hero",
              "kinds" => %w[default],
              "multiple" => true,
            },
          },
        },
      },
    }))
    edition = create(:draft_standard_edition)
    file = upload_fixture("hero_image_mobile_2x.png")

    post :create, params: { edition_id: edition.id, usage: "hero", image_kind: "topical_event_header", images: [{ image_data_attributes: { file: } }] }

    header_kind = Whitehall.image_kinds.fetch("topical_event_header")
    assert_template "admin/edition_images/index"
    assert_select ".govuk-error-summary li", "Image \"hero_image_mobile_2x.png\" is too small. Select an image that is at least #{header_kind.valid_width} pixels wide and at least #{header_kind.valid_height} pixels tall."
  end

  view_test "POST :create shows a validation error if one 'multiple' usage non-embeddable image has a duplicated filename, using the 'index' template" do
    login_authorised_user
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "images" => {
          "enabled" => "true",
          "usages" => {
            "hero" => {
              "label" => "hero",
              "kinds" => %w[default],
              "multiple" => true,
            },
          },
        },
      },
    }))
    edition = create(:draft_standard_edition)
    file = upload_fixture("hero_image_mobile_2x.png")
    create(:image, usage: "hero", edition:, image_data: build(:image_data, file:))

    post :create, params: { edition_id: edition.id, usage: "hero", image_kind: "default", images: [{ image_data_attributes: { file: } }] }

    assert_template "admin/edition_images/index"
    assert_select ".govuk-error-summary li", "Image \"hero_image_mobile_2x.png\" is not unique. All your file names must be different. Do not use special characters to create another version of the same file name."
  end

  view_test "POST :create shows a validation error if 'mulitple' of image usage is `false` and another image of same image usage is uploaded" do
    login_authorised_user
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "images" => {
          "enabled" => "true",
          "usages" => {
            "hero" => {
              "label" => "hero",
              "kinds" => %w[default],
              "multiple" => false,
            },
          },
        },
      },
    }))
    edition = create(:draft_standard_edition)
    file = upload_fixture("hero_image_mobile_2x.png")
    create(:image, usage: "hero", edition:, image_data: build(:image_data, file:))

    post :create, params: { edition_id: edition.id, usage: "hero", image_kind: "default", images: [{ image_data_attributes: { file: } }] }

    assert_redirected_to admin_edition_images_path(edition)
    assert_equal "Hero already uploaded. Delete the currently uploaded hero to upload a new hero.", flash[:alert]
  end

  view_test "POST :create with multiple invalid files shows each filename in error summary" do
    login_authorised_user
    edition = create(:draft_fatality_notice)
    files = [upload_fixture("images/50x33_gif.gif"), upload_fixture("horrible-image.64x96.jpg")]

    post :create, params: { edition_id: edition.id, usage: "govspeak_embed", image_kind: "default", images: files.map { |file| { image_data_attributes: { file: } } } }

    assert_template "admin/edition_images/index"
    assert_select ".govuk-error-summary li", /"50x33_gif.gif" is too small/
    assert_select ".govuk-error-summary li", /"horrible-image.64x96.jpg" is too small/
  end

  view_test "POST :create with mix of valid and invalid files shows only the failing filename in error summary" do
    login_authorised_user
    edition = create(:draft_fatality_notice)
    files = [upload_fixture("images/960x640_jpeg.jpg"), upload_fixture("images/50x33_gif.gif")]

    post :create, params: { edition_id: edition.id, usage: "govspeak_embed", image_kind: "default", images: files.map { |file| { image_data_attributes: { file: } } } }

    assert_template "admin/edition_images/index"
    assert_select ".govuk-error-summary li", /"50x33_gif.gif" is too small/
    assert_select ".govuk-error-summary li", { text: /960x640_jpeg.jpg/, count: 0 }
    assert_select ".gem-c-error-message"
  end

  view_test "POST :create re-renders the correct usage 'new' template on validation errors" do
    login_authorised_user
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "images" => {
          "enabled" => "true",
          "usages" => {
            "hero" => {
              "label" => "hero",
              "kinds" => %w[default topical_event_header],
              "multiple" => false,
            },
          },
        },
      },
    }))
    edition = create(:draft_standard_edition)
    file = upload_fixture("images/960x640_jpeg.jpg")

    post :create, params: { edition_id: edition.id, usage: "hero", image_kind: "topical_event_header", images: [{ image_data_attributes: { file: } }] }

    header_kind = Whitehall.image_kinds.fetch("topical_event_header")
    assert_template "admin/edition_images/new"
    assert_select "label", "Upload image"
    assert_select ".govuk-error-summary li", "Image \"960x640_jpeg.jpg\" is too small. Select an image that is at least #{header_kind.valid_width} pixels wide and at least #{header_kind.valid_height} pixels tall."
  end

  test "POST :create returns 422 for non-permitted usage" do
    login_authorised_user
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "images" => {
          "enabled" => "true",
          "usages" => {
            "hero" => {
              "label" => "hero",
              "kinds" => %w[default],
              "multiple" => false,
            },
          },
        },
      },
    }))
    edition = create(:draft_standard_edition)
    file = upload_fixture("hero_image_mobile_2x.png")
    unpermitted_usage = "govspeak_embed"

    assert_not edition.permitted_image_usages.map(&:key).include? unpermitted_usage

    post :create, params: { edition_id: edition.id, usage: unpermitted_usage, image_kind: "default", images: [{ image_data_attributes: { file: } }] }

    assert_equal 422, response.status
    assert_template "admin/errors/unprocessable_content"
  end

  test "POST :create triggers a job be queued to store image and variants in Asset Manager" do
    login_authorised_user
    edition = create(:draft_fatality_notice)
    file = upload_fixture("images/960x640_jpeg.jpg")
    model_type = ImageData.to_s
    variants = Asset.variants.values

    AssetManagerCreateAssetJob
      .expects(:perform_async)
      .with(anything, has_entries("assetable_id" => kind_of(Integer), "asset_variant" => any_of(*variants), "assetable_type" => model_type), anything, anything, anything, anything).times(7)

    post :create, params: { edition_id: edition.id, usage: "govspeak_embed", image_kind: "default", images: [{ image_data_attributes: { file: } }] }
  end

  test "POST :create passes the edition's auth_bypass_id to the new image assets" do
    login_authorised_user
    edition = create(:draft_fatality_notice, :with_auth_bypass_id)
    file = upload_fixture("images/960x640_jpeg.jpg")

    AssetManagerCreateAssetJob
      .expects(:perform_async)
      .with(anything, anything, anything, anything, anything, [edition.auth_bypass_id]).times(7)

    post :create, params: { edition_id: edition.id, usage: "govspeak_embed", image_kind: "default", images: [{ image_data_attributes: { file: } }] }
  end

  test "POST :update passes the edition's auth_bypass_id to the cropped image assets" do
    login_authorised_user
    image = build(:image)
    edition = create(:draft_fatality_notice, :with_auth_bypass_id, images: [image])

    AssetManagerCreateAssetJob
      .expects(:perform_async)
      .with(anything, anything, anything, anything, anything, [edition.auth_bypass_id]).times(7)

    response = OpenStruct.new
    response.body = File.read(File.open(Rails.root.join("test/fixtures/minister-of-funk.960x640.jpg")))
    Services.asset_manager.expects(:media).returns(response)

    post :update, params: {
      edition_id: edition.id,
      id: image.id,
      usage: "govspeak_embed",
      image_kind: "default",
      image: { image_data: { image_kind: "default", crop_data: { x: 0, y: 0, width: 960, height: 640 } } },
    }
  end

  test "POST :update renders edit page and error if asset cannot be found" do
    login_authorised_user
    image = build(:image)
    edition = create(:draft_fatality_notice, :with_auth_bypass_id, images: [image])

    Services.asset_manager.stubs(:media).raises(GdsApi::HTTPNotFound.new(404))

    post :update, params: {
      edition_id: edition.id,
      id: image.id,
      usage: "govspeak_embed",
      image_kind: "default",
      image: { image_data: { image_kind: "default", crop_data: { x: 0, y: 0, width: 960, height: 640 } } },
    }

    assert_template "admin/edition_images/edit"
  end

  view_test "POST :update renders edit page with errors if the stored image is too small to be re-cropped" do
    login_authorised_user
    image = build(:image)
    edition = create(:draft_fatality_notice, :with_auth_bypass_id, images: [image])
    default_kind = Whitehall.image_kinds.fetch("default")

    response = OpenStruct.new
    response.body = File.binread(Rails.root.join("test/fixtures/horrible-image.64x96.jpg"))
    Services.asset_manager.stubs(:media).returns(response)

    post :update, params: {
      edition_id: edition.id,
      id: image.id,
      image: { image_data: { image_kind: "default", crop_data: { x: 0, y: 0, width: 64, height: 96 } } },
    }

    assert_template "admin/edition_images/edit"
    assert_select ".govuk-error-summary li", count: 1, text: "Image \"#{image.image_data.carrierwave_image}\" is too small. Select an image that is at least #{default_kind.valid_width} pixels wide and at least #{default_kind.valid_height} pixels tall."
  end

  test "POST :create shows success message when all image assets are uploaded" do
    login_authorised_user
    edition = create(:draft_fatality_notice)
    filename = "big-cheese.960x640.jpg"
    Services.asset_manager.stubs(:create_asset).returns({ "id" => "http://asset-manager/assets/some_asset_manager_id", "name" => filename })

    post :create, params: { edition_id: edition.id, usage: "govspeak_embed", image_kind: "default", images: [{ image_data_attributes: { file: upload_fixture(filename, "image/jpeg") } }] }
    AssetManagerCreateAssetJob.drain

    assert_equal "Images successfully uploaded", flash[:notice]
  end

  test "POST :create fails to save if the edition is in a non-draft state" do
    login_authorised_user
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "images" => {
          "enabled" => "true",
          "usages" => {
            "hero" => {
              "label" => "hero",
              "kinds" => %w[default],
              "multiple" => false,
            },
          },
        },
      },
    }))
    edition = create(:published_standard_edition)
    file = upload_fixture("hero_image_mobile_2x.png")

    post :create, params: { edition_id: edition.id, usage: "hero", image_kind: "default", images: [{ image_data_attributes: { file: } }] }

    assert_response :forbidden
  end

  test "POST :update fails to save if the edition is in a non-draft state" do
    login_authorised_user
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "images" => {
          "enabled" => "true",
          "usages" => {
            "hero" => {
              "label" => "hero",
              "kinds" => %w[default],
              "multiple" => false,
            },
          },
        },
      },
    }))

    image = build(:image)
    edition = create(:superseded_standard_edition, images: [image])
    file = upload_fixture("hero_image_mobile_2x.png")

    post :update,
         params: {
           edition_id: edition.id,
           id: image.id,
           usage: "hero",
           image_kind: "default",
           image: {
             image_data_attributes: { file: file },
           },
         }

    assert_response :forbidden
  end

  test "DELETE :destroy fails to save if the edition is in a non-draft state" do
    login_authorised_user
    image1 = build(:image)
    image2 = build(:image)
    edition = create(:unpublished_standard_edition, images: [image1, image2])
    create(:edition_lead_image, edition:, image: image1)

    delete :destroy, params: { edition_id: edition.id, id: image1.id }

    assert_response :forbidden
  end

  view_test "GET :confirm_toggle_default_lead_image_behaviour asks for confirmation before removing default lead image when default lead image has not yet been opted out of" do
    login_authorised_user
    edition = create(:draft_standard_edition, image_display_option: nil)

    get :confirm_toggle_default_lead_image_behaviour, params: { edition_id: edition.id }

    assert_select "h1", text: "Update lead image default"
    assert_select "p", text: "Are you sure you want to remove the default lead image?"
  end

  view_test "GET :confirm_toggle_default_lead_image_behaviour asks for confirmation before removing default lead image when default lead image has been explicitly opted into" do
    login_authorised_user
    edition = create(:draft_standard_edition, image_display_option: "organisation_image")

    get :confirm_toggle_default_lead_image_behaviour, params: { edition_id: edition.id }

    assert_select "h1", text: "Update lead image default"
    assert_select "p", text: "Are you sure you want to remove the default lead image?"
  end

  view_test "GET :confirm_toggle_default_lead_image_behaviour asks for confirmation before adding default lead image when default lead image has been explicitly opted out of" do
    login_authorised_user
    edition = create(:draft_standard_edition, image_display_option: "no_image")

    get :confirm_toggle_default_lead_image_behaviour, params: { edition_id: edition.id }

    assert_select "h1", text: "Update lead image default"
    assert_select "p", text: "Are you sure you want to use the organisation default lead image?"
  end

  view_test "GET :confirm_toggle_default_lead_image_behaviour shows a preview of the default lead image when the edition is currently not using the default lead image" do
    login_authorised_user
    img_one = create(:featured_image_data, file: File.open(Rails.root.join("test/fixtures/minister-of-funk.960x640.jpg")))
    lead_organisation_with_image = create(:organisation, default_news_image: img_one)
    edition = create(:standard_edition, lead_organisations: [lead_organisation_with_image], image_display_option: "no_image")

    get :confirm_toggle_default_lead_image_behaviour, params: { edition_id: edition.id }

    assert_select "img.app-view-edition-resource__preview[src=?]", img_one.url(:s300)
  end

  view_test "PATCH :toggle_default_lead_image_behaviour toggles from explicitly using default lead image to not using it" do
    login_authorised_user
    edition = create(:draft_standard_edition, image_display_option: "organisation_image")

    patch :toggle_default_lead_image_behaviour, params: { edition_id: edition.id, image_display_option: "no_image" }

    assert_equal "no_image", edition.reload.image_display_option
    assert_redirected_to admin_edition_images_path(edition)
  end

  view_test "PATCH :toggle_default_lead_image_behaviour toggles from implicitly using default lead image to not using it" do
    login_authorised_user
    edition = create(:draft_standard_edition, image_display_option: nil)

    patch :toggle_default_lead_image_behaviour, params: { edition_id: edition.id, image_display_option: "no_image" }

    assert_equal "no_image", edition.reload.image_display_option
    assert_redirected_to admin_edition_images_path(edition)
  end

  view_test "PATCH :toggle_default_lead_image_behaviour toggles from not using default lead image to using it" do
    login_authorised_user
    edition = create(:draft_standard_edition, image_display_option: "no_image")

    patch :toggle_default_lead_image_behaviour, params: { edition_id: edition.id, image_display_option: "organisation_image" }

    assert_equal "organisation_image", edition.reload.image_display_option
    assert_redirected_to admin_edition_images_path(edition)
  end

  view_test "GET :index shows the Child Of Banner for a child edition" do
    login_authorised_user
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "images" => {
          "enabled" => "true",
          "usages" => {},
        },
      },
    }))
    parent_edition = create(:draft_standard_edition, title: "Parent edition")
    child_edition = create(:draft_standard_edition)
    ParentChildRelationship.create!(parent_edition:, child_document: child_edition.document)

    get :index, params: { edition_id: child_edition.id }

    assert_select ".app-c-child-of-banner__title", text: /Parent edition/
  end

  view_test "GET :index shows the Child Of Banner which links to the latest parent edition" do
    login_authorised_user
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "images" => {
          "enabled" => "true",
          "usages" => {},
        },
      },
    }))
    parent_edition = create(:draft_standard_edition, title: "Original parent edition")
    child_edition = create(:draft_standard_edition)
    ParentChildRelationship.create!(parent_edition:, child_document: child_edition.document)
    parent_edition.major_change_published_at = Time.zone.now
    parent_edition.force_publish!
    new_parent_edition = parent_edition.create_draft(create(:user))
    new_parent_edition.update!(title: "New parent edition", change_note: "New parent edition change note")

    get :index, params: { edition_id: child_edition.id }

    assert_select ".app-c-child-of-banner__title", text: /New parent edition/
    assert_select ".app-c-child-of-banner__link[href='#{child_pages_admin_standard_edition_path(new_parent_edition)}']"
  end

  def login_authorised_user
    user = create(:gds_editor)
    login_as user
  end
end

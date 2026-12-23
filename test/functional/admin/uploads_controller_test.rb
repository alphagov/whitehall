require "test_helper"

class Admin::UploadsControllerTest < ActionController::TestCase
  enable_publishes_to_publishing_api

  setup do
    @edition = create(:draft_publication, :with_alternative_format_provider, attachments: [])
    login_as :gds_editor
    @titles = []
  end

  def params_for_attachment(attachment, index)
    file_cache = attachment.attachment_data.file_cache
    @titles << "Title #{index}"
    {
      title: @titles.last,
      attachment_data_attributes: { file_cache: },
    }
  end

  def valid_create_params
    files = %w[simple.pdf whitepaper.pdf].map { |f| upload_fixture(f) }
    upload = Upload.new(@edition)
    upload.build_attachments_from_files(files)
    params = { attachments: {} }
    upload.attachments.each_with_index do |attachment, i|
      params[:attachments][i.to_s] = params_for_attachment(attachment, i + 1)
    end

    params
  end

  def invalid_create_params
    valid_create_params.tap do |params|
      params[:attachments]["0"][:title] = ""
    end
  end

  def post_to_upload_files(*files)
    params = {}

    params[:upload] = {
      files: files && files.map { |f| f && upload_fixture(f) },
    }

    post :upload_files, params: { edition_id: @edition }.merge(params)
  end

  test "Actions are unavailable on unmodifiable editions" do
    edition = create(:published_publication)
    post :create, params: { edition_id: edition, upload: valid_create_params }
    assert_response :forbidden
  end

  view_test "POST :upload_files with no files requests that files be specified" do
    post_to_upload_files(nil)

    assert_response :redirect
    assert flash[:upload_error] = "Files not selected for upload"
  end

  view_test "POST :upload_files prompts for metadata for each file" do
    post_to_upload_files("two-pages.pdf", "greenpaper.pdf")
    assert_response :success
    assert_select "input[name='upload[attachments][0][title]']"
    assert_select "input[name='upload[attachments][1][title]']"
    assert_select ".govuk-fieldset__heading", /File: two-pages.pdf/
    assert_select ".govuk-fieldset__heading", /File: greenpaper.pdf/
  end

  view_test "POST :upload_files when replacing an attachment sets to_replace_id" do
    existing_file = File.open(Rails.root.join("test/fixtures/greenpaper.pdf"))
    @edition.attachments << existing = build(:file_attachment, file: existing_file)
    post_to_upload_files("two-pages.pdf", "greenpaper.pdf")
    assert_response :success
    assert_select "input[name*='to_replace_id'][value='#{existing.attachment_data.id}']"
  end

  view_test "POST :upload_files with illegal file" do
    post_to_upload_files("two-pages.pdf", "greenpaper.pdf", "pdfinfo_dummy.sh")
    assert_response :redirect
    assert flash[:upload_error] = "Files included pdfinfo_dummy.sh: is of not allowed type \"sh\", allowed types: chm, csv, diff, doc, docx, dot, dxf, eps, gif, gml, ics, jpg, kml, odp, ods, odt, pdf, png, ppt, pptx, ps, rdf, ris, rtf, sch, txt, vcf, wsdl, xls, xlsm, xlsx, xlt, xml, xsd, xslt, zip"
  end

  view_test "POST :create with attachment metadata saves attachments to edition" do
    post :create, params: { edition_id: @edition, upload: valid_create_params }
    assert_response :redirect
    assert_equal 2, @edition.reload.attachments.count
    assert_equal @titles[0], @edition.attachments[0].title
    assert_equal @titles[1], @edition.attachments[1].title
  end

  view_test "POST :create with invalid attachments re-renders the upload form" do
    post :create, params: { edition_id: @edition, upload: invalid_create_params }

    assert_response :success
    assert_select ".gem-c-error-summary__list-item", text: /simple.pdf: Title cannot be blank/
  end

  test "POST :create associates the attachment's attachment_data object with the edition" do
    post :create, params: { edition_id: @edition, upload: valid_create_params }

    upload = assigns(:upload)
    upload.attachments.each do |attachment|
      assert_equal @edition, attachment.attachment_data.attachable
    end
  end

  test "POST :create doesnt update the publishing api" do
    Whitehall::PublishingApi
      .expects(:save_draft)
      .with(@edition).twice

    Whitehall::PublishingApi
      .expects(:save_draft)
      .with(instance_of(FileAttachment))
      .never

    post :create, params: { edition_id: @edition, upload: valid_create_params }
  end

  test "POST :create triggers a job to be queued to store the attachments in Asset Manager" do
    model_type = AttachmentData.to_s

    AssetManagerCreateAssetJob.expects(:perform_async).with { |_path, asset_params, _draft, attachable_class, attachable_id, _auth_bypass_ids|
      asset_params["assetable_id"].is_a?(Integer) &&
        asset_params["asset_variant"] == Asset.variants[:original] &&
        asset_params["assetable_type"] == model_type &&
        attachable_class == @edition.class.to_s &&
        attachable_id == @edition.id
    }.twice

    post :create, params: { edition_id: @edition, upload: valid_create_params }
  end
end

require "test_helper"

class AttachmentDataTest < ActiveSupport::TestCase
  extend Minitest::Spec::DSL
  include ActionDispatch::TestProcess

  setup do
    AttachmentUploader.enable_processing = true
    @asset_manager_id = "asset_manager_id"
  end

  teardown do
    AttachmentUploader.enable_processing = false
  end

  test "should be invalid without a file" do
    attachment = build(:attachment_data, file: nil, attachable: build(:draft_publication, id: 1))
    assert_not attachment.valid?
  end

  test "is invalid with an empty file" do
    empty_file = upload_fixture("empty_file.txt", "text/plain")
    attachment = build(:attachment_data, file: empty_file, attachable: build(:draft_publication, id: 1))
    assert_not attachment.valid?
    assert_match %r{empty file}, attachment.errors[:file].first
  end

  test "returns its attachable's auth_bypass_id when it has one" do
    auth_bypass_id = "86385d6a-f918-4c93-96bf-087218a48ced"
    attachable = Publication.new(auth_bypass_id:)
    attachment = build(:attachment_data, attachable:)

    assert_equal [auth_bypass_id], attachment.auth_bypass_ids
  end

  test "returns an empty array when its attachable has no auth_bypass_id" do
    attachable = Publication.new(auth_bypass_id: nil)
    attachment = build(:attachment_data, attachable:)

    assert_equal [], attachment.auth_bypass_ids
  end

  test "should return filename even after reloading" do
    attachment = create(:attachment_data, attachable: build(:draft_publication, id: 1))
    assert_not_nil attachment.filename
    assert_equal attachment.filename, AttachmentData.find(attachment.id).filename
  end

  test "should save content type and file size on create" do
    greenpaper_pdf = upload_fixture("greenpaper.pdf", "application/pdf")
    attachment = create(:attachment_data, file: greenpaper_pdf, attachable: build(:draft_publication, id: 1))
    attachment.reload
    assert_equal "greenpaper.pdf", attachment.filename
    assert_equal "application/pdf", attachment.content_type
    assert_equal greenpaper_pdf.size, attachment.file_size
  end

  test "should save content type and file size on update" do
    greenpaper_pdf = upload_fixture("greenpaper.pdf", "application/pdf")
    whitepaper_pdf = upload_fixture("whitepaper.pdf", "application/pdf")
    attachment = create(:attachment_data, file: greenpaper_pdf, attachable: build(:draft_publication, id: 1))
    attachment.update!(file: whitepaper_pdf)
    attachment.reload
    assert_equal "whitepaper.pdf", attachment.filename
    assert_equal "application/pdf", attachment.content_type
    assert_equal whitepaper_pdf.size, attachment.file_size
  end

  test "should set content type based on file extension when browser supplies octet-stream content type" do
    greenpaper_pdf = upload_fixture("greenpaper.pdf", "application/octet-stream")
    attachment = create(:attachment_data, file: greenpaper_pdf, attachable: build(:draft_publication, id: 1))
    attachment.reload
    assert_equal "application/pdf", attachment.content_type
  end

  test "should set content type based on file extension when browser supplies no content type" do
    greenpaper_pdf = upload_fixture("greenpaper.pdf", nil)
    attachment = create(:attachment_data, file: greenpaper_pdf, attachable: build(:draft_publication, id: 1))
    attachment.reload
    assert_equal "application/pdf", attachment.content_type
  end

  test "should allow file in the indexable whitelist to be indexed" do
    greenpaper_pdf = upload_fixture("greenpaper.pdf", nil)
    attachment = create(:attachment_data, file: greenpaper_pdf, attachable: build(:draft_publication, id: 1))
    attachment.reload
    assert_equal true, attachment.indexable?
  end

  test "should set page count for PDF on create" do
    two_pages_pdf = upload_fixture("two-pages.pdf")
    attachment = create(:attachment_data, file: two_pages_pdf, attachable: build(:draft_publication, id: 1))
    attachment.reload
    assert_equal 2, attachment.number_of_pages
  end

  test "should set page count for PDFs which have a space in their names" do
    pdf_with_spaces_in_the_name = upload_fixture("pdf with spaces in the name.pdf")
    attachment = create(:attachment_data, file: pdf_with_spaces_in_the_name, attachable: build(:draft_publication, id: 1))
    attachment.reload
    assert_equal 1, attachment.number_of_pages
  end

  test "should set page count for PDF on update" do
    two_pages_pdf = upload_fixture("two-pages.pdf")
    three_pages_pdf = upload_fixture("three-pages.pdf")
    attachment = create(:attachment_data, file: two_pages_pdf, attachable: build(:draft_publication, id: 1))
    attachment.update!(file: three_pages_pdf)
    attachment.reload
    assert_equal 3, attachment.number_of_pages
  end

  test "should set number of pages to nil if pdf-reader cannot count the number of pages" do
    greenpage_pdf = upload_fixture("greenpaper.pdf")

    errors = %w[PDF::Reader::MalformedPDFError PDF::Reader::UnsupportedFeatureError OpenSSL::Cipher::CipherError]
    errors.each do |err|
      PDF::Reader.any_instance.stubs(:page_count).raises(err.constantize)
      attachment = create(:attachment_data, file: greenpage_pdf, attachable: build(:draft_publication, id: 1))
      attachment.reload
      assert_nil attachment.number_of_pages
    end
  end

  test "should allow CSV file types as attachments" do
    sample_from_excel_csv = upload_fixture("sample-from-excel.csv")
    attachment = create(:attachment_data, file: sample_from_excel_csv, attachable: build(:draft_publication, id: 1))
    attachment.reload
    assert_equal "text/csv", attachment.content_type
  end

  test "should not set page count for non-PDF" do
    sample_from_excel_csv = upload_fixture("sample-from-excel.csv")
    attachment = create(:attachment_data, file: sample_from_excel_csv, attachable: build(:draft_publication, id: 1))
    attachment.reload
    assert_nil attachment.number_of_pages
  end

  test "should be a PDF if underlying content type is application/pdf" do
    greenpaper_pdf = upload_fixture("greenpaper.pdf", "application/pdf")
    attachment = create(:attachment_data, file: greenpaper_pdf, attachable: build(:draft_publication, id: 1))
    attachment.reload
    assert attachment.pdf?
  end

  test "should not be a PDF if underlying content type is not application/pdf" do
    sample_csv = upload_fixture("sample-from-excel.csv", "text/csv")
    attachment = create(:attachment_data, file: sample_csv, attachable: build(:draft_publication, id: 1))
    attachment.reload
    assert_not attachment.pdf?
  end

  test "should successfully create PDF from the file_cache after a validation failure" do
    greenpaper_pdf = upload_fixture("greenpaper.pdf", "application/pdf")
    attachable = create(:draft_publication, id: 1)
    attachment = build(:attachment_data, file: greenpaper_pdf, attachable:)

    second_attempt_attachment = build(:attachment_data_with_no_assets, file: nil, file_cache: attachment.file_cache, attachable:)

    Services.asset_manager.expects(:create_asset).once.with { |value|
      value[:file].path.ends_with? "greenpaper.pdf"
    }.returns("id" => "http://asset-manager/assets/#{@asset_manager_id}", "name" => "greenpaper.pdf")

    assert second_attempt_attachment.save

    AssetManagerCreateAssetJob.drain
  end

  test "should return nil file extension when no uploader present" do
    attachment = build(:attachment_data, attachable: build(:draft_publication, id: 1))
    attachment.stubs(file: nil)
    assert_nil attachment.file_extension
  end

  test "should return nil file extension when uploader filename not present" do
    attachment = build(:attachment_data, attachable: build(:draft_publication, id: 1))
    attachment.stubs(file: stub("uploader", file: stub("file", filename: nil)))
    assert_nil attachment.file_extension
  end

  test "should return file extension if filename present but file empty" do
    attachment = build(:attachment_data, attachable: build(:draft_publication, id: 1))
    file = stub("file", empty?: true, filename: "greenpaper.pdf")
    attachment.stubs(file: stub("uploader", file:))
    assert_equal "pdf", attachment.file_extension
  end

  test "should not be a csv if file not present" do
    attachment = build(:attachment_data, attachable: build(:draft_publication, id: 1))
    attachment.stubs(file: nil)
    assert_not attachment.csv?
  end

  test "should return file extension if file present" do
    greenpaper_pdf = upload_fixture("greenpaper.pdf", "application/pdf")
    attachment = build(:attachment_data, file: greenpaper_pdf, attachable: build(:draft_publication, id: 1))
    assert_equal "pdf", attachment.file_extension
  end

  test "#filename_without_extension returns the filename minus the extension" do
    greenpaper_pdf = upload_fixture("greenpaper.pdf", "application/pdf")
    attachment = build(:attachment_data, file: greenpaper_pdf, attachable: build(:draft_publication, id: 1))
    assert_equal "greenpaper", attachment.filename_without_extension
  end

  test "should ensure instances know when they've been replaced by a new instance" do
    attachable = build(:draft_publication, id: 1)
    to_be_replaced = create(:attachment_data, attachable:)
    replace_with = build(:attachment_data, attachable:)
    replace_with.to_replace_id = to_be_replaced.id
    replace_with.save!
    assert_equal replace_with, to_be_replaced.reload.replaced_by
  end

  test "order attachments by attachable ID" do
    attachment_data = build(:attachment_data)
    edition1 = build_stubbed(:edition)
    edition2 = build_stubbed(:edition)
    attachment1 = build(:file_attachment, attachable: edition2)
    attachment2 = build(:file_attachment, attachable: edition1)
    attachment_data.attachments << attachment1
    attachment_data.attachments << attachment2
    attachment_data.attachable = edition2
    attachment_data.save!
    attachment_data.reload

    assert_equal [attachment2, attachment1], attachment_data.attachments.to_a
  end
end

images = Image.unscoped
  .joins(:edition, :image_data)
  .includes(:edition, image_data: :assets)
  .where(deleted: false)
  .where(editions: { type: %w[Speech FatalityNotice], state: Edition::PUBLICLY_VISIBLE_STATES })
  .where(image_data: { created_at: Time.zone.parse("2026-09-02")..Time.current })
puts "Images found: #{images.size}"

assets = images.flat_map do |image| # all images' pairs in one list: [[speech, s960], [speech, s300], [notice, s960], ...]
  image.image_data.assets.map { |asset| [image.edition, asset] } # one image's pairs: [[speech, s960], [speech, s300], ...]
end
puts "Assets found: #{assets.size}"

assets.each do |edition, asset|
  if Services.asset_manager.asset(asset.asset_manager_id)["draft"]
    AssetManager::AssetUpdater.call(asset.asset_manager_id, {
      "draft" => false,
      "access_limited_organisation_ids" => [],
      "access_limited_user_ids" => [],
      "auth_bypass_ids" => [],
      "parent_document_url" => edition.public_url,
    })
    logger.info("#{edition.type} #{edition.id} #{asset.asset_manager_id} (#{asset.variant}): made live")
  else
    logger.info("#{edition.type} #{edition.id} #{asset.asset_manager_id} (#{asset.variant}): already live")
  end
end

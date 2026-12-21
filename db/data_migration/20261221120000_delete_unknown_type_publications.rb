# Publications with the legacy "Unknown" publication type (id 999, added in
# 617c9641da as the default for publications that pre-dated sub-types).
# Nothing live uses it any more: the remaining editions are drafts,
# unpublished or superseded, and were last touched in 2013.
#
# Editions are destroyed individually so that all the dependent records
# (authors, organisations, unpublishings, etc) go with them. Attachments and
# images are not dependent-destroyed by the model, so are cleaned up here,
# without going through the model so we don't trigger any calls to Asset
# Manager or Publishing API: nothing here is live. Publishing API content for
# the unpublished ones is deliberately left alone, so their redirects/gone
# routes keep working.
UNKNOWN_PUBLICATION_TYPE_ID = 999

db = ActiveRecord::Base.connection
id_list = ->(ids) { ids.any? ? ids.map(&:to_i).join(",") : "NULL" }

delete_from = lambda do |table, where|
  count = db.select_value("SELECT COUNT(*) FROM #{table} WHERE #{where}").to_i
  next if count.zero?

  db.execute("DELETE FROM #{table} WHERE #{where}")
  puts "    #{table}: deleted #{count}"
end

editions = Edition.unscoped.where(type: "Publication", publication_type_id: UNKNOWN_PUBLICATION_TYPE_ID)
document_ids = editions.distinct.pluck(:document_id)

puts "Deleting #{editions.count} 'Unknown' type publication editions across #{document_ids.size} documents"
editions.group(:state).count.each { |state, count| puts "  #{state}: #{count}" }

editions.find_each do |edition|
  ActiveRecord::Base.transaction do
    puts "  Deleting edition #{edition.id} (document #{edition.document_id}, #{edition.state})"

    image_data_ids = db.select_values("SELECT DISTINCT image_data_id FROM images WHERE edition_id = #{edition.id} AND image_data_id IS NOT NULL")
    attachment_data_ids = db.select_values("SELECT DISTINCT attachment_data_id FROM attachments WHERE attachable_type = 'Edition' AND attachable_id = #{edition.id} AND attachment_data_id IS NOT NULL")

    delete_from.call("attachment_sources", "attachment_id IN (SELECT id FROM attachments WHERE attachable_type = 'Edition' AND attachable_id = #{edition.id})")
    delete_from.call("images", "edition_id = #{edition.id}")
    delete_from.call("attachments", "attachable_type = 'Edition' AND attachable_id = #{edition.id}")

    # Only remove the underlying data if nothing else (e.g. a later edition of
    # the same document) still uses it.
    orphaned_image_data = db.select_values(<<~SQL)
      SELECT id FROM image_data
      WHERE id IN (#{id_list.call(image_data_ids)})
        AND NOT EXISTS (SELECT 1 FROM images WHERE images.image_data_id = image_data.id)
    SQL
    orphaned_attachment_data = db.select_values(<<~SQL)
      SELECT id FROM attachment_data
      WHERE id IN (#{id_list.call(attachment_data_ids)})
        AND NOT EXISTS (SELECT 1 FROM attachments WHERE attachments.attachment_data_id = attachment_data.id)
    SQL

    delete_from.call("assets", "assetable_type = 'ImageData' AND assetable_id IN (#{id_list.call(orphaned_image_data)})")
    delete_from.call("image_data", "id IN (#{id_list.call(orphaned_image_data)})")
    delete_from.call("assets", "assetable_type = 'AttachmentData' AND assetable_id IN (#{id_list.call(orphaned_attachment_data)})")
    delete_from.call("attachment_data", "id IN (#{id_list.call(orphaned_attachment_data)})")

    delete_from.call("versions", "item_type IN ('Edition', 'Publication') AND item_id = #{edition.id}")

    edition.destroy!
  end
end

# Documents which have no editions left are removed entirely. Any that still
# have editions of a supported type keep them, with their references to the
# latest/live edition recalculated.
Document.where(id: document_ids).find_each do |document|
  if Edition.unscoped.exists?(document_id: document.id)
    document.update_edition_references
    puts "  Document #{document.id} kept, it has other editions"
  else
    delete_from.call("versions", "item_type = 'Document' AND item_id = #{document.id}")
    document.destroy!
    puts "  Document #{document.id} deleted"
  end
end

puts "#{Edition.unscoped.where(type: 'Publication', publication_type_id: UNKNOWN_PUBLICATION_TYPE_ID).count} 'Unknown' type publications remain"

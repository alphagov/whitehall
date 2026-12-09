class Admin::PersonImagesController < Admin::BaseController
  before_action :load_person
  before_action :enforce_permissions!
  before_action :redirect_if_no_image

  def confirm_destroy; end

  def destroy
    @person.image.destroy!
    @person.reload
    @person.republish_to_publishing_api_async
    @person.republish_dependent_documents

    redirect_to admin_person_path(@person), notice: "Image deleted for #{@person.name}"
  end

private

  def load_person
    @person = Person.friendly.find(params[:person_id])
  end

  def enforce_permissions!
    enforce_permission!(:edit, @person)
  end

  def redirect_if_no_image
    redirect_to edit_admin_person_path(@person), alert: "There is no image to delete" if @person.image.blank?
  end
end

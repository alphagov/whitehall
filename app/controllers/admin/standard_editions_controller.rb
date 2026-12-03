# Trying to figure out how configurable document types work? Check the documentation: `docs/configurable_document_types.md`!
class Admin::StandardEditionsController < Admin::EditionsController
  rescue_from ConfigurableDocumentType::NotFoundError, with: :render_not_found

  MINI_SITE_DOCUMENT_TYPES = %w[mini_site_landing mini_site_child].freeze

  before_action :set_current_tab_context, only: %i[edit update]
  before_action :set_child_editions, only: %i[show child_pages navigation]
  before_action :enforce_mini_site_feature_flag, except: %i[choose_type]

  def choose_type
    @permitted_configurable_document_types = ConfigurableDocumentType.where_group(params[:group])
                                                                     .select { |type| can?(current_user, type) }
    @parent_edition = parent_edition

    render_not_found if @permitted_configurable_document_types.empty?
  end

  def change_type
    @available_types = ConfigurableDocumentType.convertible_from(@edition.configurable_document_type)
       .select { |type| can?(current_user, type) }
  end

  def change_type_preview
    @old_type = ConfigurableDocumentType.find(@edition.configurable_document_type)
    @new_type = ConfigurableDocumentType.find(params.fetch(:configurable_document_type))
  end

  def apply_change_type
    new_type_id = params.fetch(:configurable_document_type)

    if @edition.update_configurable_document_type(new_type_id)
      redirect_to admin_standard_edition_path(@edition), notice: "Document type changed successfully."
    else
      redirect_to change_type_preview_admin_standard_edition_path(@edition, configurable_document_type: new_type_id), alert: "Could not change document type."
    end
  end

  def edit
    super
    return if @current_tab_context.blank?

    tab_form = StandardEdition::TabForm.new(load_edition_from_database(@edition), @current_tab_context)
    apply_tab_errors_to_edition(tab_form) unless tab_form.valid?
  end

  def update
    @edition.assign_attributes(edition_params)

    if @current_tab_context.present?
      tab_form = StandardEdition::TabForm.new(@edition, @current_tab_context)

      if tab_form.valid?
        @edition.save_as(current_user, validate: false)
        updater.perform!(skip_can_perform_check: true)
        redirect_to redirect_param(fallback: show_or_edit_path), saved_confirmation_notice
      else
        apply_tab_errors_to_edition(tab_form)
        render_edition_update_failure
      end
    else
      # non-tabbed forms in standard edition, or non-tab pages like translations
      @edition.current_tab_context = nil
      super
    end
  end

  def features
    return render_not_found unless @edition.allows_features?

    @feature_list = @edition.load_or_create_feature_list(params[:locale])
    @locale = Locale.new(params[:locale] || :en)

    return render_not_found unless @edition.translations.pluck(:locale).include?(@locale.code.to_s)

    filter_params = params.slice(:page, :type, :author, :organisation, :title, :content_source)
                          .permit!
                          .to_h
                          .merge(
                            page_title: "GOV.UK content",
                            state: "published",
                            per_page: Admin::EditionFilter::GOVUK_DESIGN_SYSTEM_PER_PAGE,
                            feature_list: @feature_list,
                            parent_edition: (@edition if filtering_by_child_pages?),
                          )

    @filter = Admin::EditionFilter.new(Edition, current_user, filter_params)
    @tagged_editions = @filter.editions(@feature_list.locale)
    @featurable_offsite_links = @edition.offsite_links
    render :features
  end

  def show
    super
    type_instance = @edition.type_instance
    @invalid_tab_forms = type_instance.form_keys.filter_map do |tab_key|
      tab_form = StandardEdition::TabForm.new(@edition, tab_key)
      { tab_key:, label: type_instance.form(tab_key)["label"] || tab_key.humanize } unless tab_form.valid?
    end
  end

  def child_pages
    return render_not_found unless @edition.allows_child_documents?

    @new_child_page_path = new_child_page_path
  end

  def navigation
    return render_not_found unless @edition.allows_navigation?

    @navigation_items = @edition.navigation_edition.navigation_items.select { |navigation_item| can?(:see, navigation_item.child_edition) }
  end

private

  def filtering_by_child_pages?
    params[:content_source] == "child_pages" && @edition.allows_child_documents?
  end

  def enforce_permissions!
    super

    case action_name
    when "create"
      enforce_permission!(:create, @edition.type_instance)
    when "change_type_preview", "apply_change_type"
      enforce_permission!(:create, ConfigurableDocumentType.find(params.fetch(:configurable_document_type)))
    end
  end

  def new_child_page_path
    child_document_types = @edition.type_instance.allowed_child_document_types
    return admin_new_document_path(parent_edition_id: @edition.id) unless child_document_types.one?

    new_admin_standard_edition_path(configurable_document_type: child_document_types.first["document_type"], parent_edition_id: @edition.id)
  end

  def edition_class
    StandardEdition
  end

  def new_edition_params
    # Set the configurable document type for new editions based on the value from the query parameter submitted with the 'choose_type' form
    edition_params = super[:configurable_document_type].blank? ? super.merge(configurable_document_type: params[:configurable_document_type]) : super

    # Set the parent_edition_id for new editions based on the value from the query parameter submitted with the 'New document' form
    edition_params[:parent_edition_id].blank? && params[:parent_edition_id].present? ? edition_params.merge(parent_edition_id: params[:parent_edition_id]) : edition_params
  end

  def parent_edition
    StandardEdition.find_by(id: params[:parent_edition_id]) if params[:parent_edition_id].present?
  end

  def set_current_tab_context
    tab_key = params[:current_tab].presence
    @current_tab_context = tab_key if @edition.valid_tab_key?(tab_key)
  end

  def show_or_edit_path
    if params[:save].present? && @current_tab_context.present?
      edit_admin_standard_edition_path(@edition, current_tab: @current_tab_context)
    else
      super
    end
  end

  def load_edition_from_database(edition)
    LocalisedModel.new(edition_class.find(edition.id), edition.primary_locale)
  end

  # Mini sites are still in development so we're blocking access in the meantime
  def enforce_mini_site_feature_flag
    edition = @edition || edition_class.find_by(id: params[:id])
    return unless edition && MINI_SITE_DOCUMENT_TYPES.include?(edition.configurable_document_type)
    return if Flipflop.enabled?(:mini_sites)

    raise Whitehall::Authority::Errors::PermissionDenied.new(action_name.to_sym, edition)
  end

  def apply_tab_errors_to_edition(tab_form)
    @edition.errors.clear
    tab_form.errors.each { |e| @edition.errors.add(e.attribute, e.message) }
  end

  def render_not_found
    render "admin/errors/not_found", status: :not_found
  end

  def set_child_editions
    if @edition.allows_child_documents?
      @child_editions = @edition.child_editions.select { |child_edition| can?(:see, child_edition) }
    end
    if @edition.parent_edition.present?
      @other_child_editions = @edition.other_child_editions.select { |other_child_edition| can?(:see, other_child_edition) }
    end
  end
end

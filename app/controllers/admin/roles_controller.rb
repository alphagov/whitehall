class Admin::RolesController < Admin::BaseController
  before_action :load_role, only: %i[edit update destroy]
  before_action :build_role, only: %i[create]
  before_action :enforce_permissions!, only: %i[create edit update destroy]

  def index
    @roles = Role.includes(:role_appointments, :current_people, :translations, organisations: [:translations])
                  .order("organisation_translations.name, roles.type DESC, roles.permanent_secretary DESC, role_translations.name")
  end

  def new
    @role = Role.new
  end

  def create
    if @role.save
      redirect_to index_or_edit_path, notice: %("#{@role.name}" created.)
    else
      render :new
    end
  end

  def edit
    @role = Role.find(params[:id])
  end

  def update
    recast_role_to_selected_type
    enforce_permissions!
    if @role.update(role_params)
      redirect_to index_or_edit_path, notice: %("#{@role.name}" updated.)
    else
      render :edit
    end
  end

  def confirm_destroy
    @role = Role.find(params[:id])
  end

  def destroy
    notice = %("#{@role.name}" destroyed.)
    if @role.destroy
      redirect_to(admin_roles_path, notice:)
    else
      message = "Cannot destroy a role with appointments, organisations, or documents"
      redirect_to admin_roles_path, alert: message
    end
  end

private

  def enforce_permissions!
    enforce_permission!(:administer, @role)
  end

  def index_or_edit_path
    if params[:save_and_continue].present?
      edit_admin_role_path(@role)
    else
      admin_roles_path
    end
  end

  def load_role
    @role = Role.find(params[:id])
  end

  def build_role
    @role = Role.new(role_params)
  end

  def role_params
    params.require(:role).permit(
      :name,
      :role_type,
      :whip_organisation_id,
      :role_payment_type_id,
      :attends_cabinet_type_id,
      :responsibilities,
      organisation_ids: [],
      worldwide_organisation_ids: [],
    ).merge(type: sti_type)
  end

  def sti_type
    RoleTypePresenter.role_attributes_from(params[:role][:role_type])[:type]
  end

  def recast_role_to_selected_type
    klass = Role.descendants.find { |descendant| descendant.name == sti_type }
    return if klass.nil? || @role.instance_of?(klass)

    @role = @role.becomes!(klass)
  end
end

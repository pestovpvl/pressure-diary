class TagsController < ApplicationController
  before_action :set_tag, only: %i[edit update destroy]

  def index
    @tag = Current.user.tags.new
    load_tags
  end

  def new
    redirect_to tags_path
  end

  def create
    @tag = Current.user.tags.new(tag_params.merge(kind: :custom))

    if @tag.save
      redirect_to tags_path, notice: t("messages.tag_created")
    else
      load_tags
      render :index, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @tag.update(tag_params)
      redirect_to tags_path, notice: t("messages.tag_updated")
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @tag.destroy!
    redirect_to tags_path, status: :see_other, notice: t("messages.tag_deleted")
  end

  private
    def set_tag
      @tag = Current.user.tags.custom_tags.find(params[:id])
    end

    def load_tags
      @custom_tags = Current.user.tags.custom_tags
      @system_tags = Tag.system_tags
    end

    def tag_params
      params.expect(tag: [ :name ])
    end
end

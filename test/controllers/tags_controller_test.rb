require "test_helper"

class TagsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    sign_in_as @user
  end

  test "creates normalizes updates and deletes a custom tag" do
    assert_difference("@user.tags.count", 1) do
      post tags_path, params: { tag: { name: "  После   прогулки " } }
    end
    tag = @user.tags.last
    assert_equal "После прогулки", tag.name
    assert_equal "после прогулки", tag.normalized_name

    patch tag_path(tag), params: { tag: { name: "Прогулка" } }
    assert_redirected_to tags_path
    assert_equal "Прогулка", tag.reload.name

    assert_difference("Tag.count", -1) { delete tag_path(tag) }
  end

  test "does not expose another user's custom tag" do
    foreign = users(:two).tags.create!(name: "Чужой", kind: :custom)
    get edit_tag_path(foreign)
    assert_response :not_found
    patch tag_path(foreign), params: { tag: { name: "Изменённый" } }
    assert_response :not_found
    delete tag_path(foreign)
    assert_response :not_found
  end

  test "system tags cannot be edited or deleted" do
    system_tag = Tag.system_tags.first
    get edit_tag_path(system_tag)
    assert_response :not_found
    delete tag_path(system_tag)
    assert_response :not_found
    assert Tag.exists?(system_tag.id)
  end
end

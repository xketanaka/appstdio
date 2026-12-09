class AddVisibilityToProjects < ActiveRecord::Migration[8.1]
  def change
    add_column :projects, :visibility, :string, null: false, default: "private"
    add_check_constraint :projects, "visibility IN ('private', 'internal')", name: "projects_visibility_check"
  end
end

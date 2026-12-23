module Projects
  # プロジェクトの課題（doc/issues.md の「課題の画面」）。開けるのは、プロジェクトを開ける人。
  # 作る・直すのも同じ人。消せるのは Issues::Issue#deletable_by? の人
  class IssuesController < ApplicationController
    include ProjectContext

    # 一覧の見方（2列目）。open は完了でないもの、mine はそのうち自分が担当のもの
    VIEWS = %w[open mine all].freeze
    PER_PAGE = 50

    before_action :open_issues_project
    before_action :project_issues_enabled_required
    before_action :set_issue, only: [:show, :edit, :update, :destroy]
    before_action :set_choices, only: [:new, :create, :edit, :update]
    layout "project_issues"

    def index
      @view = VIEWS.include?(params[:view]) ? params[:view] : "open"
      issues = @project.issues
      issues = issues.unclosed unless @view == "all"
      issues = issues.where(assignee: current_tenant_user) if @view == "mine"

      page = [params[:page].to_i, 1].max
      issues = issues.includes(:status, :priority, :assignee).order(number: :desc)
        .offset((page - 1) * PER_PAGE).limit(PER_PAGE + 1).to_a
      @next_page = (page + 1 if issues.size > PER_PAGE)
      @issues = issues.first(PER_PAGE)

      render partial: "rows", layout: false if page > 1
    end

    def show
      @deletable = @issue.deletable_by?(current_tenant_user)
    end

    def new
      @issue = Issues::Issue.build_in(@project, author: current_tenant_user)
    end

    def create
      @issue = Issues::Issue.build_in(@project, author: current_tenant_user)
      @issue.assign_attributes(issue_params)

      if @issue.create_numbered
        redirect_to project_issue_path(@project, @issue), notice: t(".done", number: @issue.number)
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
    end

    def update
      if @issue.update(issue_params)
        redirect_to project_issue_path(@project, @issue), notice: t("messages.saved")
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      raise ActiveRecord::RecordNotFound unless @issue.deletable_by?(current_tenant_user)

      @issue.destroy!
      redirect_to project_issues_path(@project), notice: t(".done", number: @issue.number)
    end

    private

    def open_issues_project
      open_project(params[:project_id])
    end

    def set_issue
      @issue = @project.issues.includes(:status, :priority, :assignee, :author).find_by!(number: params[:number])
    end

    # 作成・編集の欄の選択肢。ステータスと優先度はプロジェクトの一覧の順
    def set_choices
      @status_choices = @project.project_issue_statuses.includes(:status).map { [it.name, it.status_id] }
      @priority_choices = @project.project_issue_priorities.includes(:priority).map { [it.name, it.priority_id] }
      @assignee_choices = @project.assignee_candidates.map { [it.display_name, it.id] }
    end

    def issue_params
      params.expect(issues_issue: [:title, :description, :status_id, :priority_id, :assignee_id, :due_on])
    end
  end
end

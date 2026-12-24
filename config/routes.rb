Rails.application.routes.draw do
  # Active Storage 標準のダイレクトアップロードの受け口は、ログインも権限も確かめずに保存先への
  # 書き込みを許す。ファイル機能は自前の受け口（files/api/nodes#prepare_upload）を使うので塞ぐ。
  # Active Storage のルートより先に描くこと（先に一致したものが使われる）
  post "/rails/active_storage/direct_uploads" => proc { [404, {}, []] }

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # 運営者画面のプロセスは所有者ロールで RLS を素通りするので、利用テナント側の画面を出さない
  if Rails.configuration.x.ops_console
    namespace :ops do
      get    "login"  => "sessions#new",     as: :login
      post   "login"  => "sessions#create"
      delete "logout" => "sessions#destroy", as: :logout

      resources :password_resets, only: [:new, :create, :edit, :update], param: :token

      get   "invitations/:token" => "invitations#show", as: :invitation
      patch "invitations/:token" => "invitations#update"

      resource :password, only: [:edit, :update]

      resources :operators, only: [:index, :new, :create, :edit, :update, :destroy] do
        member do
          get  :confirm_suspend
          post :suspend
          post :resume
          post :resend_invitation
          get  :confirm_destroy
        end
      end

      resources :tenants, only: [:index, :show, :new, :create] do
        member do
          get  :confirm_suspend
          post :suspend
          post :resume
        end
      end
      root "tenants#index"
    end

    root to: redirect("/ops")

    # テナントを作って最初のオーナーを招待するメールに、利用者側の URL を書くためだけに持つ。メールのジョブは
    # このプロセスで動くこともある。利用者側と同じパスにすること。このプロセスでは開けない
    get "invitations/:token" => proc { [404, {}, []] }, as: :invitation
    get "login" => proc { [404, {}, []] }, as: :login
  else
    mount LetterOpenerWeb::Engine, at: "/letter_opener" if Rails.env.development?

    get    "login"  => "sessions#new",     as: :login
    post   "login"  => "sessions#create"
    delete "logout" => "sessions#destroy", as: :logout

    resources :password_resets, only: [:new, :create, :edit, :update], param: :token

    get   "invitations/:token" => "invitations#show", as: :invitation
    patch "invitations/:token" => "invitations#update"

    get  "select_tenant" => "tenant_selections#new", as: :select_tenant
    post "select_tenant" => "tenant_selections#create"

    resource :profile, only: [:show, :update] do
      resource :avatar, only: [:update, :destroy], module: :profiles
    end
    # version は画像の blob の id。差し替えると URL が変わるので、ブラウザに長くキャッシュさせられる
    get "avatars/:id/:version" => "avatars#show", as: :avatar

    resources :projects, only: [:index, :show] do
      get :resume, on: :collection
      resource :settings, only: [:show, :update], module: :projects
      resources :issues, param: :number, module: :projects
      resources :project_issue_statuses, path: "settings/statuses", module: :projects, only: [:create, :destroy] do
        member do
          get :confirm_destroy
          patch :move
          patch :make_initial
        end
      end
      resources :issue_statuses, path: "settings/pool_statuses", module: :projects, only: [:edit, :update, :destroy] do
        get :confirm_destroy, on: :member
      end
      resources :project_issue_priorities, path: "settings/priorities", module: :projects, only: [:create, :destroy] do
        member do
          get :confirm_destroy
          patch :move
          patch :make_default
        end
      end
    end

    namespace :files do
      # 画面はすべて同じ入れ物のページ。URL は app/javascript/files/router.ts と揃えること
      root "app#show"
      get "my_drive" => "app#show", as: :my_drive
      get "folders/:id" => "app#show", as: :folder
      get "shared" => "app#show", as: :shared_items
      get "group_drives" => "app#show", as: :group_drives
      get "project_drives" => "app#show", as: :project_drives
      get "trash" => "app#show", as: :trash
      get "search" => "app#show", as: :search

      namespace :api, defaults: { format: :json } do
        get "tree" => "trees#show"
        get "share_candidates" => "share_candidates#index"
        get "tree/children" => "trees#children"
        get "drives/shared" => "folders#show", defaults: { drive: "shared" }
        get "drives/mine" => "folders#show", defaults: { drive: "personal" }
        get "drives/:section" => "drive_sections#show", as: :drive_section, constraints: { section: /group_drives|project_drives/ }
        get "folders/:id" => "folders#show", as: :folder
        post "folders" => "folders#create", as: :folders
        resources :nodes, only: [] do
          collection do
            post :move
            post :trash
            post :restore
            post :purge
            post :prepare_upload
            post :upload
          end
          member do
            get :download
            patch :rename
          end
          resource :permissions, only: [:show, :update]
          resources :activities, only: [:index]
          resources :versions, only: [:index, :create, :update] do
            collection do
              post :prepare_upload
            end
            member do
              get :download
              post :restore
            end
          end
        end
        get "shared" => "shared_items#index"
        get "trash" => "trash#index"
        get "search" => "searches#show"
        resource :privileged_mode, only: [:create, :destroy]
        # id はグループの id
        resources :group_drives, only: [:index] do
          member do
            post :enable
            post :disable
          end
        end
      end
    end

    namespace :management do
      resources :users do
        collection do
          get :suspended
          get :group_candidates
        end
        member do
          get :confirm_destroy
          get :confirm_suspend
          post :suspend
          post :reactivate
          post :resend_invitation
        end
        resource :avatar, only: :destroy, module: :users
      end
      resources :groups do
        get :suspended, on: :collection
        member do
          get :sub_members
          get :member_candidates
          get :confirm_destroy
          get :edit_members
          patch :update_members
          get :confirm_suspend
          post :suspend
          post :reactivate
        end
      end
      resources :projects do
        get :suspended, on: :collection
        member do
          get :confirm_destroy
          get :edit_members
          patch :update_members
          get :confirm_suspend
          post :suspend
          post :reactivate
        end
      end
      resource :issue_settings, only: [:show]
      resources :issue_statuses, only: [:new, :create, :edit, :update, :destroy] do
        member do
          get :confirm_destroy
          patch :move
        end
      end
      resources :issue_priorities, only: [:new, :create, :edit, :update, :destroy] do
        member do
          get :confirm_destroy
          patch :move
          patch :make_default
        end
      end
      resource :tenant_setting, only: [:show, :edit, :update]
      root to: redirect("/management/users")
    end

    get '/', controller: :sessions, action: :index, as: :top_page
  end
end

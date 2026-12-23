SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: citext; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS citext WITH SCHEMA public;


--
-- Name: EXTENSION citext; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION citext IS 'data type for case-insensitive character strings';


--
-- Name: files_node_kind; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.files_node_kind AS ENUM (
    'folder',
    'file'
);


--
-- Name: files_nodes_cascade_ancestor_ids(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.files_nodes_cascade_ancestor_ids() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  UPDATE files_nodes SET ancestor_ids = '{}' WHERE parent_id = NEW.id;
  RETURN NULL;
END;
$$;


--
-- Name: files_nodes_set_ancestor_ids(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.files_nodes_set_ancestor_ids() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NEW.parent_id IS NULL THEN
    NEW.ancestor_ids := '{}';
  ELSE
    SELECT ancestor_ids || id, drive_id INTO NEW.ancestor_ids, NEW.drive_id
    FROM files_nodes WHERE id = NEW.parent_id;
    IF NEW.id = ANY(NEW.ancestor_ids) THEN
      RAISE EXCEPTION 'files_nodes % cannot be moved under itself', NEW.id
        USING ERRCODE = 'check_violation';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: active_storage_attachments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.active_storage_attachments (
    id bigint NOT NULL,
    name character varying NOT NULL,
    record_type character varying NOT NULL,
    record_id bigint NOT NULL,
    blob_id bigint NOT NULL,
    created_at timestamp(6) without time zone NOT NULL
);


--
-- Name: active_storage_attachments_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.active_storage_attachments_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: active_storage_attachments_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.active_storage_attachments_id_seq OWNED BY public.active_storage_attachments.id;


--
-- Name: active_storage_blobs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.active_storage_blobs (
    id bigint NOT NULL,
    key character varying NOT NULL,
    filename character varying NOT NULL,
    content_type character varying,
    metadata text,
    service_name character varying NOT NULL,
    byte_size bigint NOT NULL,
    checksum character varying,
    created_at timestamp(6) without time zone NOT NULL
);


--
-- Name: active_storage_blobs_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.active_storage_blobs_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: active_storage_blobs_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.active_storage_blobs_id_seq OWNED BY public.active_storage_blobs.id;


--
-- Name: active_storage_variant_records; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.active_storage_variant_records (
    id bigint NOT NULL,
    blob_id bigint NOT NULL,
    variation_digest character varying NOT NULL
);


--
-- Name: active_storage_variant_records_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.active_storage_variant_records_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: active_storage_variant_records_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.active_storage_variant_records_id_seq OWNED BY public.active_storage_variant_records.id;


--
-- Name: ar_internal_metadata; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ar_internal_metadata (
    key character varying NOT NULL,
    value character varying,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: files_activities; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.files_activities (
    id bigint NOT NULL,
    tenant_id uuid NOT NULL,
    node_id bigint,
    actor_id bigint,
    action character varying NOT NULL,
    detail jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT files_activities_action_check CHECK (((action)::text = ANY ((ARRAY['created'::character varying, 'updated'::character varying, 'renamed'::character varying, 'moved'::character varying, 'deleted'::character varying, 'restored'::character varying, 'purged'::character varying, 'shared'::character varying])::text[])))
);


--
-- Name: files_activities_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.files_activities_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: files_activities_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.files_activities_id_seq OWNED BY public.files_activities.id;


--
-- Name: files_drives; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.files_drives (
    id bigint NOT NULL,
    tenant_id uuid NOT NULL,
    kind character varying NOT NULL,
    owner_id bigint,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    group_id bigint,
    disabled_at timestamp(6) without time zone,
    CONSTRAINT files_drives_kind_check CHECK (((((kind)::text = 'shared'::text) AND (owner_id IS NULL) AND (group_id IS NULL) AND (disabled_at IS NULL)) OR (((kind)::text = 'personal'::text) AND (owner_id IS NOT NULL) AND (group_id IS NULL) AND (disabled_at IS NULL)) OR (((kind)::text = 'group'::text) AND (owner_id IS NULL))))
);


--
-- Name: files_drives_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.files_drives_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: files_drives_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.files_drives_id_seq OWNED BY public.files_drives.id;


--
-- Name: files_nodes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.files_nodes (
    id bigint NOT NULL,
    tenant_id uuid NOT NULL,
    drive_id bigint NOT NULL,
    parent_id bigint,
    kind public.files_node_kind NOT NULL,
    name character varying NOT NULL,
    creator_id bigint,
    current_version_id bigint,
    byte_size bigint DEFAULT 0 NOT NULL,
    deleted_at timestamp(6) without time zone,
    deleted_root_id bigint,
    deleted_by_id bigint,
    purged_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    ancestor_ids bigint[] DEFAULT '{}'::bigint[] NOT NULL,
    CONSTRAINT files_nodes_folder_size_check CHECK (((kind = 'file'::public.files_node_kind) OR (byte_size = 0))),
    CONSTRAINT files_nodes_folder_version_check CHECK (((kind = 'file'::public.files_node_kind) OR (current_version_id IS NULL)))
);


--
-- Name: files_nodes_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.files_nodes_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: files_nodes_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.files_nodes_id_seq OWNED BY public.files_nodes.id;


--
-- Name: files_permissions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.files_permissions (
    id bigint NOT NULL,
    tenant_id uuid NOT NULL,
    node_id bigint NOT NULL,
    group_id bigint,
    tenant_user_id bigint,
    role character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT files_permissions_role_check CHECK (((role)::text = ANY ((ARRAY['viewer'::character varying, 'editor'::character varying, 'manager'::character varying, 'none'::character varying])::text[]))),
    CONSTRAINT files_permissions_subject_check CHECK (((group_id IS NULL) <> (tenant_user_id IS NULL)))
);


--
-- Name: files_permissions_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.files_permissions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: files_permissions_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.files_permissions_id_seq OWNED BY public.files_permissions.id;


--
-- Name: files_settings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.files_settings (
    id bigint NOT NULL,
    tenant_id uuid NOT NULL,
    enabled boolean DEFAULT false NOT NULL,
    storage_limit_bytes bigint DEFAULT '10737418240'::bigint NOT NULL,
    storage_used_bytes bigint DEFAULT 0 NOT NULL,
    version_retention_days integer,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT files_settings_retention_check CHECK (((version_retention_days IS NULL) OR (version_retention_days > 0))),
    CONSTRAINT files_settings_used_check CHECK ((storage_used_bytes >= 0))
);


--
-- Name: files_settings_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.files_settings_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: files_settings_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.files_settings_id_seq OWNED BY public.files_settings.id;


--
-- Name: files_versions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.files_versions (
    id bigint NOT NULL,
    tenant_id uuid NOT NULL,
    node_id bigint NOT NULL,
    number integer NOT NULL,
    label character varying,
    byte_size bigint NOT NULL,
    content_type character varying,
    creator_id bigint,
    purged_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: files_versions_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.files_versions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: files_versions_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.files_versions_id_seq OWNED BY public.files_versions.id;


--
-- Name: group_labelings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.group_labelings (
    id bigint NOT NULL,
    tenant_id uuid NOT NULL,
    group_id bigint NOT NULL,
    group_label_id bigint NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: group_labelings_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.group_labelings_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: group_labelings_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.group_labelings_id_seq OWNED BY public.group_labelings.id;


--
-- Name: group_labels; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.group_labels (
    id bigint NOT NULL,
    tenant_id uuid NOT NULL,
    name character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: group_labels_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.group_labels_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: group_labels_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.group_labels_id_seq OWNED BY public.group_labels.id;


--
-- Name: group_members; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.group_members (
    id bigint NOT NULL,
    tenant_id uuid NOT NULL,
    group_id bigint NOT NULL,
    tenant_user_id bigint NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    role character varying DEFAULT 'member'::character varying NOT NULL,
    CONSTRAINT group_members_role_check CHECK (((role)::text = ANY ((ARRAY['member'::character varying, 'leader'::character varying])::text[])))
);


--
-- Name: group_members_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.group_members_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: group_members_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.group_members_id_seq OWNED BY public.group_members.id;


--
-- Name: groups; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.groups (
    id bigint NOT NULL,
    tenant_id uuid NOT NULL,
    parent_id bigint,
    kind character varying DEFAULT 'department'::character varying NOT NULL,
    name character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    suspended_at timestamp(6) without time zone,
    suspended_by_id bigint,
    suspended_path character varying[],
    suspension_root_id bigint,
    CONSTRAINT groups_kind_check CHECK (((kind)::text = ANY ((ARRAY['department'::character varying, 'everyone'::character varying, 'project_root'::character varying, 'project'::character varying])::text[]))),
    CONSTRAINT groups_suspension_check CHECK ((((suspended_at IS NULL) = (suspension_root_id IS NULL)) AND ((suspended_at IS NULL) = (suspended_path IS NULL))))
);


--
-- Name: groups_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.groups_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: groups_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.groups_id_seq OWNED BY public.groups.id;


--
-- Name: issues_issues; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.issues_issues (
    id bigint NOT NULL,
    tenant_id uuid NOT NULL,
    project_id bigint NOT NULL,
    number integer NOT NULL,
    title character varying NOT NULL,
    description text DEFAULT ''::text NOT NULL,
    status_id bigint NOT NULL,
    priority_id bigint NOT NULL,
    assignee_id bigint,
    author_id bigint NOT NULL,
    due_on date,
    custom jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: issues_issues_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.issues_issues_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: issues_issues_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.issues_issues_id_seq OWNED BY public.issues_issues.id;


--
-- Name: issues_priorities; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.issues_priorities (
    id bigint NOT NULL,
    tenant_id uuid NOT NULL,
    name character varying NOT NULL,
    "position" integer NOT NULL,
    used_by_new_projects boolean DEFAULT false NOT NULL,
    selected_by_default boolean DEFAULT false NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: issues_priorities_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.issues_priorities_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: issues_priorities_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.issues_priorities_id_seq OWNED BY public.issues_priorities.id;


--
-- Name: issues_project_priorities; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.issues_project_priorities (
    id bigint NOT NULL,
    tenant_id uuid NOT NULL,
    project_id bigint NOT NULL,
    priority_id bigint NOT NULL,
    "position" integer NOT NULL,
    selected_by_default boolean DEFAULT false NOT NULL
);


--
-- Name: issues_project_priorities_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.issues_project_priorities_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: issues_project_priorities_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.issues_project_priorities_id_seq OWNED BY public.issues_project_priorities.id;


--
-- Name: issues_project_statuses; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.issues_project_statuses (
    id bigint NOT NULL,
    tenant_id uuid NOT NULL,
    project_id bigint NOT NULL,
    status_id bigint NOT NULL,
    "position" integer NOT NULL,
    initial boolean DEFAULT false NOT NULL
);


--
-- Name: issues_project_statuses_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.issues_project_statuses_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: issues_project_statuses_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.issues_project_statuses_id_seq OWNED BY public.issues_project_statuses.id;


--
-- Name: issues_settings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.issues_settings (
    id bigint NOT NULL,
    tenant_id uuid NOT NULL,
    enabled boolean DEFAULT true NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    author_can_delete boolean DEFAULT true NOT NULL
);


--
-- Name: issues_settings_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.issues_settings_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: issues_settings_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.issues_settings_id_seq OWNED BY public.issues_settings.id;


--
-- Name: issues_statuses; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.issues_statuses (
    id bigint NOT NULL,
    tenant_id uuid NOT NULL,
    name character varying NOT NULL,
    category character varying NOT NULL,
    description character varying DEFAULT ''::character varying NOT NULL,
    "position" integer NOT NULL,
    used_by_new_projects boolean DEFAULT false NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT issues_statuses_category_check CHECK (((category)::text = ANY ((ARRAY['open'::character varying, 'in_progress'::character varying, 'closed'::character varying])::text[])))
);


--
-- Name: issues_statuses_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.issues_statuses_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: issues_statuses_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.issues_statuses_id_seq OWNED BY public.issues_statuses.id;


--
-- Name: operators; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.operators (
    id bigint NOT NULL,
    email public.citext NOT NULL,
    password_digest character varying NOT NULL,
    display_name character varying NOT NULL,
    status character varying DEFAULT 'active'::character varying NOT NULL,
    last_signed_in_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    invitation_sent_at timestamp(6) without time zone,
    CONSTRAINT operators_status_check CHECK (((status)::text = ANY ((ARRAY['invited'::character varying, 'active'::character varying, 'suspended'::character varying])::text[])))
);


--
-- Name: operators_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.operators_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: operators_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.operators_id_seq OWNED BY public.operators.id;


--
-- Name: project_visits; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.project_visits (
    id bigint NOT NULL,
    tenant_id uuid NOT NULL,
    tenant_user_id bigint NOT NULL,
    project_id bigint NOT NULL,
    visited_at timestamp(6) without time zone NOT NULL
);


--
-- Name: project_visits_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.project_visits_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: project_visits_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.project_visits_id_seq OWNED BY public.project_visits.id;


--
-- Name: projects; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.projects (
    id bigint NOT NULL,
    tenant_id uuid NOT NULL,
    group_id bigint NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    visibility character varying DEFAULT 'private'::character varying NOT NULL,
    issues_enabled boolean DEFAULT true NOT NULL,
    next_issue_number integer DEFAULT 1 NOT NULL,
    CONSTRAINT projects_visibility_check CHECK (((visibility)::text = ANY ((ARRAY['private'::character varying, 'internal'::character varying])::text[])))
);


--
-- Name: projects_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.projects_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: projects_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.projects_id_seq OWNED BY public.projects.id;


--
-- Name: schema_migrations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.schema_migrations (
    version character varying NOT NULL
);


--
-- Name: tenant_settings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.tenant_settings (
    id bigint NOT NULL,
    tenant_id uuid NOT NULL,
    title_label character varying,
    title_color character varying,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    projects_enabled boolean DEFAULT false NOT NULL,
    invitation_expiry_days integer DEFAULT 3 NOT NULL,
    CONSTRAINT tenant_settings_invitation_expiry_days_check CHECK (((invitation_expiry_days >= 1) AND (invitation_expiry_days <= 30))),
    CONSTRAINT tenant_settings_title_color_check CHECK (((title_color)::text ~ '^#[0-9a-f]{6}$'::text))
);


--
-- Name: tenant_settings_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.tenant_settings_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: tenant_settings_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.tenant_settings_id_seq OWNED BY public.tenant_settings.id;


--
-- Name: tenant_user_labelings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.tenant_user_labelings (
    id bigint NOT NULL,
    tenant_id uuid NOT NULL,
    tenant_user_id bigint NOT NULL,
    tenant_user_label_id bigint NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: tenant_user_labelings_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.tenant_user_labelings_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: tenant_user_labelings_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.tenant_user_labelings_id_seq OWNED BY public.tenant_user_labelings.id;


--
-- Name: tenant_user_labels; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.tenant_user_labels (
    id bigint NOT NULL,
    tenant_id uuid NOT NULL,
    name character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: tenant_user_labels_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.tenant_user_labels_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: tenant_user_labels_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.tenant_user_labels_id_seq OWNED BY public.tenant_user_labels.id;


--
-- Name: tenant_users; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.tenant_users (
    id bigint NOT NULL,
    tenant_id uuid NOT NULL,
    user_id bigint NOT NULL,
    display_name character varying NOT NULL,
    role character varying DEFAULT 'member'::character varying NOT NULL,
    status character varying DEFAULT 'invited'::character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    suspended_at timestamp(6) without time zone,
    suspended_by_id bigint,
    invitation_sent_at timestamp(6) without time zone,
    CONSTRAINT tenant_users_role_check CHECK (((role)::text = ANY ((ARRAY['owner'::character varying, 'admin'::character varying, 'member'::character varying])::text[]))),
    CONSTRAINT tenant_users_status_check CHECK (((status)::text = ANY ((ARRAY['invited'::character varying, 'active'::character varying, 'suspended'::character varying, 'deleted'::character varying])::text[])))
);


--
-- Name: own_memberships(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.own_memberships() RETURNS SETOF public.tenant_users
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'pg_catalog', 'public'
    AS $$
    SELECT * FROM tenant_users
     WHERE user_id = NULLIF(current_setting('app.user_id', true), '')::bigint
  $$;


--
-- Name: tenant_users_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.tenant_users_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: tenant_users_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.tenant_users_id_seq OWNED BY public.tenant_users.id;


--
-- Name: tenants; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.tenants (
    id uuid DEFAULT uuidv7() NOT NULL,
    name character varying NOT NULL,
    status character varying DEFAULT 'active'::character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    suspended_at timestamp(6) without time zone,
    suspended_by_id bigint,
    CONSTRAINT tenants_status_check CHECK (((status)::text = ANY ((ARRAY['active'::character varying, 'suspended'::character varying])::text[])))
);


--
-- Name: users; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.users (
    id bigint NOT NULL,
    email public.citext NOT NULL,
    password_digest character varying NOT NULL,
    email_verified_at timestamp(6) without time zone,
    email_verification_token character varying,
    email_verification_token_expires_at timestamp(6) without time zone,
    last_signed_in_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: users_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.users_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: users_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.users_id_seq OWNED BY public.users.id;


--
-- Name: active_storage_attachments id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_attachments ALTER COLUMN id SET DEFAULT nextval('public.active_storage_attachments_id_seq'::regclass);


--
-- Name: active_storage_blobs id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_blobs ALTER COLUMN id SET DEFAULT nextval('public.active_storage_blobs_id_seq'::regclass);


--
-- Name: active_storage_variant_records id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_variant_records ALTER COLUMN id SET DEFAULT nextval('public.active_storage_variant_records_id_seq'::regclass);


--
-- Name: files_activities id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_activities ALTER COLUMN id SET DEFAULT nextval('public.files_activities_id_seq'::regclass);


--
-- Name: files_drives id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_drives ALTER COLUMN id SET DEFAULT nextval('public.files_drives_id_seq'::regclass);


--
-- Name: files_nodes id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_nodes ALTER COLUMN id SET DEFAULT nextval('public.files_nodes_id_seq'::regclass);


--
-- Name: files_permissions id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_permissions ALTER COLUMN id SET DEFAULT nextval('public.files_permissions_id_seq'::regclass);


--
-- Name: files_settings id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_settings ALTER COLUMN id SET DEFAULT nextval('public.files_settings_id_seq'::regclass);


--
-- Name: files_versions id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_versions ALTER COLUMN id SET DEFAULT nextval('public.files_versions_id_seq'::regclass);


--
-- Name: group_labelings id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.group_labelings ALTER COLUMN id SET DEFAULT nextval('public.group_labelings_id_seq'::regclass);


--
-- Name: group_labels id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.group_labels ALTER COLUMN id SET DEFAULT nextval('public.group_labels_id_seq'::regclass);


--
-- Name: group_members id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.group_members ALTER COLUMN id SET DEFAULT nextval('public.group_members_id_seq'::regclass);


--
-- Name: groups id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.groups ALTER COLUMN id SET DEFAULT nextval('public.groups_id_seq'::regclass);


--
-- Name: issues_issues id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.issues_issues ALTER COLUMN id SET DEFAULT nextval('public.issues_issues_id_seq'::regclass);


--
-- Name: issues_priorities id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.issues_priorities ALTER COLUMN id SET DEFAULT nextval('public.issues_priorities_id_seq'::regclass);


--
-- Name: issues_project_priorities id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.issues_project_priorities ALTER COLUMN id SET DEFAULT nextval('public.issues_project_priorities_id_seq'::regclass);


--
-- Name: issues_project_statuses id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.issues_project_statuses ALTER COLUMN id SET DEFAULT nextval('public.issues_project_statuses_id_seq'::regclass);


--
-- Name: issues_settings id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.issues_settings ALTER COLUMN id SET DEFAULT nextval('public.issues_settings_id_seq'::regclass);


--
-- Name: issues_statuses id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.issues_statuses ALTER COLUMN id SET DEFAULT nextval('public.issues_statuses_id_seq'::regclass);


--
-- Name: operators id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.operators ALTER COLUMN id SET DEFAULT nextval('public.operators_id_seq'::regclass);


--
-- Name: project_visits id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.project_visits ALTER COLUMN id SET DEFAULT nextval('public.project_visits_id_seq'::regclass);


--
-- Name: projects id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.projects ALTER COLUMN id SET DEFAULT nextval('public.projects_id_seq'::regclass);


--
-- Name: tenant_settings id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tenant_settings ALTER COLUMN id SET DEFAULT nextval('public.tenant_settings_id_seq'::regclass);


--
-- Name: tenant_user_labelings id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tenant_user_labelings ALTER COLUMN id SET DEFAULT nextval('public.tenant_user_labelings_id_seq'::regclass);


--
-- Name: tenant_user_labels id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tenant_user_labels ALTER COLUMN id SET DEFAULT nextval('public.tenant_user_labels_id_seq'::regclass);


--
-- Name: tenant_users id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tenant_users ALTER COLUMN id SET DEFAULT nextval('public.tenant_users_id_seq'::regclass);


--
-- Name: users id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users ALTER COLUMN id SET DEFAULT nextval('public.users_id_seq'::regclass);


--
-- Name: active_storage_attachments active_storage_attachments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_attachments
    ADD CONSTRAINT active_storage_attachments_pkey PRIMARY KEY (id);


--
-- Name: active_storage_blobs active_storage_blobs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_blobs
    ADD CONSTRAINT active_storage_blobs_pkey PRIMARY KEY (id);


--
-- Name: active_storage_variant_records active_storage_variant_records_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_variant_records
    ADD CONSTRAINT active_storage_variant_records_pkey PRIMARY KEY (id);


--
-- Name: ar_internal_metadata ar_internal_metadata_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ar_internal_metadata
    ADD CONSTRAINT ar_internal_metadata_pkey PRIMARY KEY (key);


--
-- Name: files_activities files_activities_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_activities
    ADD CONSTRAINT files_activities_pkey PRIMARY KEY (id);


--
-- Name: files_drives files_drives_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_drives
    ADD CONSTRAINT files_drives_pkey PRIMARY KEY (id);


--
-- Name: files_nodes files_nodes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_nodes
    ADD CONSTRAINT files_nodes_pkey PRIMARY KEY (id);


--
-- Name: files_permissions files_permissions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_permissions
    ADD CONSTRAINT files_permissions_pkey PRIMARY KEY (id);


--
-- Name: files_settings files_settings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_settings
    ADD CONSTRAINT files_settings_pkey PRIMARY KEY (id);


--
-- Name: files_versions files_versions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_versions
    ADD CONSTRAINT files_versions_pkey PRIMARY KEY (id);


--
-- Name: group_labelings group_labelings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.group_labelings
    ADD CONSTRAINT group_labelings_pkey PRIMARY KEY (id);


--
-- Name: group_labels group_labels_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.group_labels
    ADD CONSTRAINT group_labels_pkey PRIMARY KEY (id);


--
-- Name: group_members group_members_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.group_members
    ADD CONSTRAINT group_members_pkey PRIMARY KEY (id);


--
-- Name: groups groups_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.groups
    ADD CONSTRAINT groups_pkey PRIMARY KEY (id);


--
-- Name: issues_issues issues_issues_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.issues_issues
    ADD CONSTRAINT issues_issues_pkey PRIMARY KEY (id);


--
-- Name: issues_priorities issues_priorities_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.issues_priorities
    ADD CONSTRAINT issues_priorities_pkey PRIMARY KEY (id);


--
-- Name: issues_project_priorities issues_project_priorities_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.issues_project_priorities
    ADD CONSTRAINT issues_project_priorities_pkey PRIMARY KEY (id);


--
-- Name: issues_project_statuses issues_project_statuses_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.issues_project_statuses
    ADD CONSTRAINT issues_project_statuses_pkey PRIMARY KEY (id);


--
-- Name: issues_settings issues_settings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.issues_settings
    ADD CONSTRAINT issues_settings_pkey PRIMARY KEY (id);


--
-- Name: issues_statuses issues_statuses_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.issues_statuses
    ADD CONSTRAINT issues_statuses_pkey PRIMARY KEY (id);


--
-- Name: operators operators_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.operators
    ADD CONSTRAINT operators_pkey PRIMARY KEY (id);


--
-- Name: project_visits project_visits_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.project_visits
    ADD CONSTRAINT project_visits_pkey PRIMARY KEY (id);


--
-- Name: projects projects_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.projects
    ADD CONSTRAINT projects_pkey PRIMARY KEY (id);


--
-- Name: schema_migrations schema_migrations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.schema_migrations
    ADD CONSTRAINT schema_migrations_pkey PRIMARY KEY (version);


--
-- Name: tenant_settings tenant_settings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tenant_settings
    ADD CONSTRAINT tenant_settings_pkey PRIMARY KEY (id);


--
-- Name: tenant_user_labelings tenant_user_labelings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tenant_user_labelings
    ADD CONSTRAINT tenant_user_labelings_pkey PRIMARY KEY (id);


--
-- Name: tenant_user_labels tenant_user_labels_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tenant_user_labels
    ADD CONSTRAINT tenant_user_labels_pkey PRIMARY KEY (id);


--
-- Name: tenant_users tenant_users_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tenant_users
    ADD CONSTRAINT tenant_users_pkey PRIMARY KEY (id);


--
-- Name: tenants tenants_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tenants
    ADD CONSTRAINT tenants_pkey PRIMARY KEY (id);


--
-- Name: users users_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_pkey PRIMARY KEY (id);


--
-- Name: idx_on_tenant_user_id_tenant_user_label_id_7236d75314; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX idx_on_tenant_user_id_tenant_user_label_id_7236d75314 ON public.tenant_user_labelings USING btree (tenant_user_id, tenant_user_label_id);


--
-- Name: index_active_storage_attachments_on_blob_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_active_storage_attachments_on_blob_id ON public.active_storage_attachments USING btree (blob_id);


--
-- Name: index_active_storage_attachments_uniqueness; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_active_storage_attachments_uniqueness ON public.active_storage_attachments USING btree (record_type, record_id, name, blob_id);


--
-- Name: index_active_storage_blobs_on_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_active_storage_blobs_on_key ON public.active_storage_blobs USING btree (key);


--
-- Name: index_active_storage_variant_records_uniqueness; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_active_storage_variant_records_uniqueness ON public.active_storage_variant_records USING btree (blob_id, variation_digest);


--
-- Name: index_files_activities_on_node_id_and_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_files_activities_on_node_id_and_created_at ON public.files_activities USING btree (node_id, created_at);


--
-- Name: index_files_activities_on_tenant_id_and_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_files_activities_on_tenant_id_and_created_at ON public.files_activities USING btree (tenant_id, created_at);


--
-- Name: index_files_drives_on_group_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_files_drives_on_group_id ON public.files_drives USING btree (group_id) WHERE (group_id IS NOT NULL);


--
-- Name: index_files_drives_on_owner_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_files_drives_on_owner_id ON public.files_drives USING btree (owner_id) WHERE ((kind)::text = 'personal'::text);


--
-- Name: index_files_drives_on_shared_per_tenant; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_files_drives_on_shared_per_tenant ON public.files_drives USING btree (tenant_id) WHERE ((kind)::text = 'shared'::text);


--
-- Name: index_files_drives_on_tenant_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_files_drives_on_tenant_id ON public.files_drives USING btree (tenant_id);


--
-- Name: index_files_nodes_on_current_version_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_files_nodes_on_current_version_id ON public.files_nodes USING btree (current_version_id);


--
-- Name: index_files_nodes_on_deleted_root_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_files_nodes_on_deleted_root_id ON public.files_nodes USING btree (deleted_root_id);


--
-- Name: index_files_nodes_on_drive_id_and_parent_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_files_nodes_on_drive_id_and_parent_id ON public.files_nodes USING btree (drive_id, parent_id);


--
-- Name: index_files_nodes_on_parent_id_and_name; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_files_nodes_on_parent_id_and_name ON public.files_nodes USING btree (parent_id, name) WHERE ((deleted_at IS NULL) AND (parent_id IS NOT NULL));


--
-- Name: index_files_nodes_on_root_per_drive; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_files_nodes_on_root_per_drive ON public.files_nodes USING btree (drive_id) WHERE (parent_id IS NULL);


--
-- Name: index_files_nodes_on_tenant_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_files_nodes_on_tenant_id ON public.files_nodes USING btree (tenant_id);


--
-- Name: index_files_permissions_on_group_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_files_permissions_on_group_id ON public.files_permissions USING btree (group_id);


--
-- Name: index_files_permissions_on_node_id_and_group_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_files_permissions_on_node_id_and_group_id ON public.files_permissions USING btree (node_id, group_id) WHERE (group_id IS NOT NULL);


--
-- Name: index_files_permissions_on_node_id_and_tenant_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_files_permissions_on_node_id_and_tenant_user_id ON public.files_permissions USING btree (node_id, tenant_user_id) WHERE (tenant_user_id IS NOT NULL);


--
-- Name: index_files_permissions_on_tenant_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_files_permissions_on_tenant_id ON public.files_permissions USING btree (tenant_id);


--
-- Name: index_files_permissions_on_tenant_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_files_permissions_on_tenant_user_id ON public.files_permissions USING btree (tenant_user_id);


--
-- Name: index_files_settings_on_tenant_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_files_settings_on_tenant_id ON public.files_settings USING btree (tenant_id);


--
-- Name: index_files_versions_on_node_id_and_number; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_files_versions_on_node_id_and_number ON public.files_versions USING btree (node_id, number);


--
-- Name: index_files_versions_on_tenant_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_files_versions_on_tenant_id ON public.files_versions USING btree (tenant_id);


--
-- Name: index_group_labelings_on_group_id_and_group_label_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_group_labelings_on_group_id_and_group_label_id ON public.group_labelings USING btree (group_id, group_label_id);


--
-- Name: index_group_labelings_on_group_label_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_group_labelings_on_group_label_id ON public.group_labelings USING btree (group_label_id);


--
-- Name: index_group_labelings_on_tenant_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_group_labelings_on_tenant_id ON public.group_labelings USING btree (tenant_id);


--
-- Name: index_group_labels_on_tenant_id_and_name; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_group_labels_on_tenant_id_and_name ON public.group_labels USING btree (tenant_id, name);


--
-- Name: index_group_members_on_group_id_and_tenant_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_group_members_on_group_id_and_tenant_user_id ON public.group_members USING btree (group_id, tenant_user_id);


--
-- Name: index_group_members_on_tenant_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_group_members_on_tenant_id ON public.group_members USING btree (tenant_id);


--
-- Name: index_group_members_on_tenant_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_group_members_on_tenant_user_id ON public.group_members USING btree (tenant_user_id);


--
-- Name: index_groups_on_active_name_under_parent; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_groups_on_active_name_under_parent ON public.groups USING btree (tenant_id, parent_id, name) WHERE ((parent_id IS NOT NULL) AND (suspended_at IS NULL));


--
-- Name: index_groups_on_active_root_name; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_groups_on_active_root_name ON public.groups USING btree (tenant_id, name) WHERE ((parent_id IS NULL) AND (suspended_at IS NULL));


--
-- Name: index_groups_on_everyone_per_tenant; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_groups_on_everyone_per_tenant ON public.groups USING btree (tenant_id) WHERE ((kind)::text = 'everyone'::text);


--
-- Name: index_groups_on_project_root_per_tenant; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_groups_on_project_root_per_tenant ON public.groups USING btree (tenant_id) WHERE ((kind)::text = 'project_root'::text);


--
-- Name: index_groups_on_suspension_root_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_groups_on_suspension_root_id ON public.groups USING btree (suspension_root_id);


--
-- Name: index_groups_on_tenant_id_and_parent_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_groups_on_tenant_id_and_parent_id ON public.groups USING btree (tenant_id, parent_id);


--
-- Name: index_groups_on_tenant_id_and_suspended_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_groups_on_tenant_id_and_suspended_at ON public.groups USING btree (tenant_id, suspended_at) WHERE (suspended_at IS NOT NULL);


--
-- Name: index_issues_issues_on_assignee_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_issues_issues_on_assignee_id ON public.issues_issues USING btree (assignee_id);


--
-- Name: index_issues_issues_on_author_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_issues_issues_on_author_id ON public.issues_issues USING btree (author_id);


--
-- Name: index_issues_issues_on_custom; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_issues_issues_on_custom ON public.issues_issues USING gin (custom);


--
-- Name: index_issues_issues_on_priority_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_issues_issues_on_priority_id ON public.issues_issues USING btree (priority_id);


--
-- Name: index_issues_issues_on_project_id_and_number; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_issues_issues_on_project_id_and_number ON public.issues_issues USING btree (project_id, number);


--
-- Name: index_issues_issues_on_status_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_issues_issues_on_status_id ON public.issues_issues USING btree (status_id);


--
-- Name: index_issues_priorities_on_default_per_tenant; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_issues_priorities_on_default_per_tenant ON public.issues_priorities USING btree (tenant_id) WHERE selected_by_default;


--
-- Name: index_issues_priorities_on_tenant_id_and_name; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_issues_priorities_on_tenant_id_and_name ON public.issues_priorities USING btree (tenant_id, name);


--
-- Name: index_issues_project_priorities_on_default_per_project; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_issues_project_priorities_on_default_per_project ON public.issues_project_priorities USING btree (project_id) WHERE selected_by_default;


--
-- Name: index_issues_project_priorities_on_priority_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_issues_project_priorities_on_priority_id ON public.issues_project_priorities USING btree (priority_id);


--
-- Name: index_issues_project_priorities_on_project_id_and_priority_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_issues_project_priorities_on_project_id_and_priority_id ON public.issues_project_priorities USING btree (project_id, priority_id);


--
-- Name: index_issues_project_statuses_on_initial_per_project; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_issues_project_statuses_on_initial_per_project ON public.issues_project_statuses USING btree (project_id) WHERE initial;


--
-- Name: index_issues_project_statuses_on_project_id_and_status_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_issues_project_statuses_on_project_id_and_status_id ON public.issues_project_statuses USING btree (project_id, status_id);


--
-- Name: index_issues_project_statuses_on_status_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_issues_project_statuses_on_status_id ON public.issues_project_statuses USING btree (status_id);


--
-- Name: index_issues_settings_on_tenant_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_issues_settings_on_tenant_id ON public.issues_settings USING btree (tenant_id);


--
-- Name: index_issues_statuses_on_tenant_id_and_name; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_issues_statuses_on_tenant_id_and_name ON public.issues_statuses USING btree (tenant_id, name);


--
-- Name: index_operators_on_email; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_operators_on_email ON public.operators USING btree (email);


--
-- Name: index_project_visits_on_project_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_project_visits_on_project_id ON public.project_visits USING btree (project_id);


--
-- Name: index_project_visits_on_tenant_user_id_and_project_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_project_visits_on_tenant_user_id_and_project_id ON public.project_visits USING btree (tenant_user_id, project_id);


--
-- Name: index_projects_on_group_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_projects_on_group_id ON public.projects USING btree (group_id);


--
-- Name: index_projects_on_tenant_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_projects_on_tenant_id ON public.projects USING btree (tenant_id);


--
-- Name: index_tenant_settings_on_tenant_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_tenant_settings_on_tenant_id ON public.tenant_settings USING btree (tenant_id);


--
-- Name: index_tenant_user_labelings_on_tenant_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_tenant_user_labelings_on_tenant_id ON public.tenant_user_labelings USING btree (tenant_id);


--
-- Name: index_tenant_user_labelings_on_tenant_user_label_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_tenant_user_labelings_on_tenant_user_label_id ON public.tenant_user_labelings USING btree (tenant_user_label_id);


--
-- Name: index_tenant_user_labels_on_tenant_id_and_name; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_tenant_user_labels_on_tenant_id_and_name ON public.tenant_user_labels USING btree (tenant_id, name);


--
-- Name: index_tenant_users_on_tenant_id_and_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_tenant_users_on_tenant_id_and_user_id ON public.tenant_users USING btree (tenant_id, user_id) WHERE ((status)::text <> 'deleted'::text);


--
-- Name: index_tenant_users_on_user_id_and_tenant_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_tenant_users_on_user_id_and_tenant_id ON public.tenant_users USING btree (user_id, tenant_id);


--
-- Name: index_users_on_email; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_users_on_email ON public.users USING btree (email);


--
-- Name: index_users_on_email_verification_token; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_users_on_email_verification_token ON public.users USING btree (email_verification_token) WHERE (email_verification_token IS NOT NULL);


--
-- Name: files_nodes files_nodes_cascade_ancestor_ids; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER files_nodes_cascade_ancestor_ids AFTER UPDATE OF parent_id, ancestor_ids ON public.files_nodes FOR EACH ROW WHEN ((old.ancestor_ids IS DISTINCT FROM new.ancestor_ids)) EXECUTE FUNCTION public.files_nodes_cascade_ancestor_ids();


--
-- Name: files_nodes files_nodes_set_ancestor_ids; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER files_nodes_set_ancestor_ids BEFORE INSERT OR UPDATE OF parent_id, ancestor_ids ON public.files_nodes FOR EACH ROW EXECUTE FUNCTION public.files_nodes_set_ancestor_ids();


--
-- Name: tenants fk_rails_016b7cc972; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tenants
    ADD CONSTRAINT fk_rails_016b7cc972 FOREIGN KEY (suspended_by_id) REFERENCES public.operators(id);


--
-- Name: project_visits fk_rails_018317a639; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.project_visits
    ADD CONSTRAINT fk_rails_018317a639 FOREIGN KEY (project_id) REFERENCES public.projects(id) ON DELETE CASCADE;


--
-- Name: files_nodes fk_rails_036eed7978; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_nodes
    ADD CONSTRAINT fk_rails_036eed7978 FOREIGN KEY (current_version_id) REFERENCES public.files_versions(id) ON DELETE SET NULL;


--
-- Name: issues_issues fk_rails_06e17f86d3; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.issues_issues
    ADD CONSTRAINT fk_rails_06e17f86d3 FOREIGN KEY (status_id) REFERENCES public.issues_statuses(id);


--
-- Name: groups fk_rails_13822f50e5; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.groups
    ADD CONSTRAINT fk_rails_13822f50e5 FOREIGN KEY (tenant_id) REFERENCES public.tenants(id) ON DELETE CASCADE;


--
-- Name: groups fk_rails_1e46d54d65; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.groups
    ADD CONSTRAINT fk_rails_1e46d54d65 FOREIGN KEY (suspension_root_id) REFERENCES public.groups(id) ON DELETE SET NULL;


--
-- Name: files_nodes fk_rails_21a3ca0c04; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_nodes
    ADD CONSTRAINT fk_rails_21a3ca0c04 FOREIGN KEY (creator_id) REFERENCES public.tenant_users(id) ON DELETE SET NULL;


--
-- Name: files_nodes fk_rails_275e61ed0b; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_nodes
    ADD CONSTRAINT fk_rails_275e61ed0b FOREIGN KEY (parent_id) REFERENCES public.files_nodes(id) ON DELETE CASCADE;


--
-- Name: files_drives fk_rails_2b1e25a6ad; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_drives
    ADD CONSTRAINT fk_rails_2b1e25a6ad FOREIGN KEY (owner_id) REFERENCES public.tenant_users(id) ON DELETE CASCADE;


--
-- Name: files_activities fk_rails_3037e5d5e9; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_activities
    ADD CONSTRAINT fk_rails_3037e5d5e9 FOREIGN KEY (node_id) REFERENCES public.files_nodes(id) ON DELETE SET NULL;


--
-- Name: issues_issues fk_rails_32e23edde3; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.issues_issues
    ADD CONSTRAINT fk_rails_32e23edde3 FOREIGN KEY (author_id) REFERENCES public.tenant_users(id);


--
-- Name: files_permissions fk_rails_32e6c168ad; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_permissions
    ADD CONSTRAINT fk_rails_32e6c168ad FOREIGN KEY (tenant_id) REFERENCES public.tenants(id) ON DELETE CASCADE;


--
-- Name: issues_project_priorities fk_rails_343db9f435; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.issues_project_priorities
    ADD CONSTRAINT fk_rails_343db9f435 FOREIGN KEY (project_id) REFERENCES public.projects(id) ON DELETE CASCADE;


--
-- Name: files_nodes fk_rails_396179183d; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_nodes
    ADD CONSTRAINT fk_rails_396179183d FOREIGN KEY (drive_id) REFERENCES public.files_drives(id) ON DELETE CASCADE;


--
-- Name: issues_project_statuses fk_rails_3c073e4e90; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.issues_project_statuses
    ADD CONSTRAINT fk_rails_3c073e4e90 FOREIGN KEY (project_id) REFERENCES public.projects(id) ON DELETE CASCADE;


--
-- Name: tenant_settings fk_rails_3edf7ce8f1; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tenant_settings
    ADD CONSTRAINT fk_rails_3edf7ce8f1 FOREIGN KEY (tenant_id) REFERENCES public.tenants(id) ON DELETE CASCADE;


--
-- Name: issues_issues fk_rails_40c11ad9bb; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.issues_issues
    ADD CONSTRAINT fk_rails_40c11ad9bb FOREIGN KEY (project_id) REFERENCES public.projects(id) ON DELETE CASCADE;


--
-- Name: issues_issues fk_rails_4e7b4f8180; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.issues_issues
    ADD CONSTRAINT fk_rails_4e7b4f8180 FOREIGN KEY (assignee_id) REFERENCES public.tenant_users(id);


--
-- Name: issues_project_priorities fk_rails_50ee77d36a; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.issues_project_priorities
    ADD CONSTRAINT fk_rails_50ee77d36a FOREIGN KEY (priority_id) REFERENCES public.issues_priorities(id);


--
-- Name: files_nodes fk_rails_5307dfb34f; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_nodes
    ADD CONSTRAINT fk_rails_5307dfb34f FOREIGN KEY (deleted_root_id) REFERENCES public.files_nodes(id) ON DELETE CASCADE;


--
-- Name: tenant_user_labelings fk_rails_5652c355ed; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tenant_user_labelings
    ADD CONSTRAINT fk_rails_5652c355ed FOREIGN KEY (tenant_user_label_id) REFERENCES public.tenant_user_labels(id) ON DELETE CASCADE;


--
-- Name: files_activities fk_rails_5e3aef7a16; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_activities
    ADD CONSTRAINT fk_rails_5e3aef7a16 FOREIGN KEY (tenant_id) REFERENCES public.tenants(id) ON DELETE CASCADE;


--
-- Name: group_labels fk_rails_5fefa46e60; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.group_labels
    ADD CONSTRAINT fk_rails_5fefa46e60 FOREIGN KEY (tenant_id) REFERENCES public.tenants(id) ON DELETE CASCADE;


--
-- Name: issues_priorities fk_rails_6ac670c672; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.issues_priorities
    ADD CONSTRAINT fk_rails_6ac670c672 FOREIGN KEY (tenant_id) REFERENCES public.tenants(id) ON DELETE CASCADE;


--
-- Name: group_labelings fk_rails_6de1d94f0c; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.group_labelings
    ADD CONSTRAINT fk_rails_6de1d94f0c FOREIGN KEY (group_id) REFERENCES public.groups(id) ON DELETE CASCADE;


--
-- Name: files_settings fk_rails_782386ed63; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_settings
    ADD CONSTRAINT fk_rails_782386ed63 FOREIGN KEY (tenant_id) REFERENCES public.tenants(id) ON DELETE CASCADE;


--
-- Name: group_members fk_rails_7a0abeaa65; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.group_members
    ADD CONSTRAINT fk_rails_7a0abeaa65 FOREIGN KEY (tenant_user_id) REFERENCES public.tenant_users(id) ON DELETE CASCADE;


--
-- Name: group_labelings fk_rails_7afaf5f4e7; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.group_labelings
    ADD CONSTRAINT fk_rails_7afaf5f4e7 FOREIGN KEY (tenant_id) REFERENCES public.tenants(id) ON DELETE CASCADE;


--
-- Name: files_permissions fk_rails_7bbecc3711; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_permissions
    ADD CONSTRAINT fk_rails_7bbecc3711 FOREIGN KEY (node_id) REFERENCES public.files_nodes(id) ON DELETE CASCADE;


--
-- Name: issues_statuses fk_rails_7d074be076; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.issues_statuses
    ADD CONSTRAINT fk_rails_7d074be076 FOREIGN KEY (tenant_id) REFERENCES public.tenants(id) ON DELETE CASCADE;


--
-- Name: files_activities fk_rails_7dd9f8a06b; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_activities
    ADD CONSTRAINT fk_rails_7dd9f8a06b FOREIGN KEY (actor_id) REFERENCES public.tenant_users(id) ON DELETE SET NULL;


--
-- Name: project_visits fk_rails_7e0f737954; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.project_visits
    ADD CONSTRAINT fk_rails_7e0f737954 FOREIGN KEY (tenant_user_id) REFERENCES public.tenant_users(id) ON DELETE CASCADE;


--
-- Name: issues_project_statuses fk_rails_7e92a6e249; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.issues_project_statuses
    ADD CONSTRAINT fk_rails_7e92a6e249 FOREIGN KEY (status_id) REFERENCES public.issues_statuses(id);


--
-- Name: project_visits fk_rails_85de39d6b1; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.project_visits
    ADD CONSTRAINT fk_rails_85de39d6b1 FOREIGN KEY (tenant_id) REFERENCES public.tenants(id) ON DELETE CASCADE;


--
-- Name: tenant_users fk_rails_8cc56e211a; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tenant_users
    ADD CONSTRAINT fk_rails_8cc56e211a FOREIGN KEY (suspended_by_id) REFERENCES public.tenant_users(id) ON DELETE SET NULL;


--
-- Name: tenant_user_labelings fk_rails_8f2ec4eaca; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tenant_user_labelings
    ADD CONSTRAINT fk_rails_8f2ec4eaca FOREIGN KEY (tenant_user_id) REFERENCES public.tenant_users(id) ON DELETE CASCADE;


--
-- Name: active_storage_variant_records fk_rails_993965df05; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_variant_records
    ADD CONSTRAINT fk_rails_993965df05 FOREIGN KEY (blob_id) REFERENCES public.active_storage_blobs(id);


--
-- Name: group_labelings fk_rails_a3b1c3286d; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.group_labelings
    ADD CONSTRAINT fk_rails_a3b1c3286d FOREIGN KEY (group_label_id) REFERENCES public.group_labels(id) ON DELETE CASCADE;


--
-- Name: projects fk_rails_a3d5742497; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.projects
    ADD CONSTRAINT fk_rails_a3d5742497 FOREIGN KEY (group_id) REFERENCES public.groups(id) ON DELETE CASCADE;


--
-- Name: files_versions fk_rails_b7337e7741; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_versions
    ADD CONSTRAINT fk_rails_b7337e7741 FOREIGN KEY (creator_id) REFERENCES public.tenant_users(id) ON DELETE SET NULL;


--
-- Name: issues_issues fk_rails_b7ecb03072; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.issues_issues
    ADD CONSTRAINT fk_rails_b7ecb03072 FOREIGN KEY (priority_id) REFERENCES public.issues_priorities(id);


--
-- Name: files_nodes fk_rails_bccaddf537; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_nodes
    ADD CONSTRAINT fk_rails_bccaddf537 FOREIGN KEY (deleted_by_id) REFERENCES public.tenant_users(id) ON DELETE SET NULL;


--
-- Name: groups fk_rails_be49f097d1; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.groups
    ADD CONSTRAINT fk_rails_be49f097d1 FOREIGN KEY (parent_id) REFERENCES public.groups(id) ON DELETE CASCADE;


--
-- Name: active_storage_attachments fk_rails_c3b3935057; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_attachments
    ADD CONSTRAINT fk_rails_c3b3935057 FOREIGN KEY (blob_id) REFERENCES public.active_storage_blobs(id);


--
-- Name: projects fk_rails_c6b5275ea1; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.projects
    ADD CONSTRAINT fk_rails_c6b5275ea1 FOREIGN KEY (tenant_id) REFERENCES public.tenants(id) ON DELETE CASCADE;


--
-- Name: files_drives fk_rails_ccbb849065; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_drives
    ADD CONSTRAINT fk_rails_ccbb849065 FOREIGN KEY (tenant_id) REFERENCES public.tenants(id) ON DELETE CASCADE;


--
-- Name: files_versions fk_rails_d6a08f0ebf; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_versions
    ADD CONSTRAINT fk_rails_d6a08f0ebf FOREIGN KEY (tenant_id) REFERENCES public.tenants(id) ON DELETE CASCADE;


--
-- Name: issues_project_statuses fk_rails_d9e3c0420a; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.issues_project_statuses
    ADD CONSTRAINT fk_rails_d9e3c0420a FOREIGN KEY (tenant_id) REFERENCES public.tenants(id) ON DELETE CASCADE;


--
-- Name: tenant_user_labels fk_rails_de79cf4997; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tenant_user_labels
    ADD CONSTRAINT fk_rails_de79cf4997 FOREIGN KEY (tenant_id) REFERENCES public.tenants(id) ON DELETE CASCADE;


--
-- Name: tenant_users fk_rails_e15916f8bf; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tenant_users
    ADD CONSTRAINT fk_rails_e15916f8bf FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: tenant_users fk_rails_e3b237e564; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tenant_users
    ADD CONSTRAINT fk_rails_e3b237e564 FOREIGN KEY (tenant_id) REFERENCES public.tenants(id) ON DELETE CASCADE;


--
-- Name: issues_issues fk_rails_e5b3ec4499; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.issues_issues
    ADD CONSTRAINT fk_rails_e5b3ec4499 FOREIGN KEY (tenant_id) REFERENCES public.tenants(id) ON DELETE CASCADE;


--
-- Name: files_permissions fk_rails_e637e287a4; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_permissions
    ADD CONSTRAINT fk_rails_e637e287a4 FOREIGN KEY (group_id) REFERENCES public.groups(id) ON DELETE CASCADE;


--
-- Name: issues_settings fk_rails_e9edf7106a; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.issues_settings
    ADD CONSTRAINT fk_rails_e9edf7106a FOREIGN KEY (tenant_id) REFERENCES public.tenants(id) ON DELETE CASCADE;


--
-- Name: group_members fk_rails_e9fdb70ec5; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.group_members
    ADD CONSTRAINT fk_rails_e9fdb70ec5 FOREIGN KEY (group_id) REFERENCES public.groups(id) ON DELETE CASCADE;


--
-- Name: tenant_user_labelings fk_rails_ea86057b82; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tenant_user_labelings
    ADD CONSTRAINT fk_rails_ea86057b82 FOREIGN KEY (tenant_id) REFERENCES public.tenants(id) ON DELETE CASCADE;


--
-- Name: files_versions fk_rails_f262e14a74; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_versions
    ADD CONSTRAINT fk_rails_f262e14a74 FOREIGN KEY (node_id) REFERENCES public.files_nodes(id) ON DELETE CASCADE;


--
-- Name: group_members fk_rails_f45936ea8a; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.group_members
    ADD CONSTRAINT fk_rails_f45936ea8a FOREIGN KEY (tenant_id) REFERENCES public.tenants(id) ON DELETE CASCADE;


--
-- Name: issues_project_priorities fk_rails_f507c716ee; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.issues_project_priorities
    ADD CONSTRAINT fk_rails_f507c716ee FOREIGN KEY (tenant_id) REFERENCES public.tenants(id) ON DELETE CASCADE;


--
-- Name: files_nodes fk_rails_f66ac37be2; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_nodes
    ADD CONSTRAINT fk_rails_f66ac37be2 FOREIGN KEY (tenant_id) REFERENCES public.tenants(id) ON DELETE CASCADE;


--
-- Name: groups fk_rails_f8349f70ea; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.groups
    ADD CONSTRAINT fk_rails_f8349f70ea FOREIGN KEY (suspended_by_id) REFERENCES public.tenant_users(id) ON DELETE SET NULL;


--
-- Name: files_permissions fk_rails_f8fa1ce4b3; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_permissions
    ADD CONSTRAINT fk_rails_f8fa1ce4b3 FOREIGN KEY (tenant_user_id) REFERENCES public.tenant_users(id) ON DELETE CASCADE;


--
-- Name: files_drives fk_rails_fdd0086ef6; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.files_drives
    ADD CONSTRAINT fk_rails_fdd0086ef6 FOREIGN KEY (group_id) REFERENCES public.groups(id) ON DELETE SET NULL;


--
-- Name: files_activities; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.files_activities ENABLE ROW LEVEL SECURITY;

--
-- Name: files_activities files_activities_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY files_activities_delete ON public.files_activities FOR DELETE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: files_activities files_activities_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY files_activities_insert ON public.files_activities FOR INSERT TO appstdio_app WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: files_activities files_activities_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY files_activities_select ON public.files_activities FOR SELECT TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: files_activities files_activities_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY files_activities_update ON public.files_activities FOR UPDATE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: files_drives; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.files_drives ENABLE ROW LEVEL SECURITY;

--
-- Name: files_drives files_drives_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY files_drives_delete ON public.files_drives FOR DELETE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: files_drives files_drives_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY files_drives_insert ON public.files_drives FOR INSERT TO appstdio_app WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: files_drives files_drives_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY files_drives_select ON public.files_drives FOR SELECT TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: files_drives files_drives_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY files_drives_update ON public.files_drives FOR UPDATE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: files_nodes; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.files_nodes ENABLE ROW LEVEL SECURITY;

--
-- Name: files_nodes files_nodes_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY files_nodes_delete ON public.files_nodes FOR DELETE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: files_nodes files_nodes_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY files_nodes_insert ON public.files_nodes FOR INSERT TO appstdio_app WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: files_nodes files_nodes_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY files_nodes_select ON public.files_nodes FOR SELECT TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: files_nodes files_nodes_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY files_nodes_update ON public.files_nodes FOR UPDATE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: files_permissions; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.files_permissions ENABLE ROW LEVEL SECURITY;

--
-- Name: files_permissions files_permissions_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY files_permissions_delete ON public.files_permissions FOR DELETE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: files_permissions files_permissions_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY files_permissions_insert ON public.files_permissions FOR INSERT TO appstdio_app WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: files_permissions files_permissions_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY files_permissions_select ON public.files_permissions FOR SELECT TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: files_permissions files_permissions_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY files_permissions_update ON public.files_permissions FOR UPDATE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: files_settings; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.files_settings ENABLE ROW LEVEL SECURITY;

--
-- Name: files_settings files_settings_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY files_settings_delete ON public.files_settings FOR DELETE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: files_settings files_settings_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY files_settings_insert ON public.files_settings FOR INSERT TO appstdio_app WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: files_settings files_settings_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY files_settings_select ON public.files_settings FOR SELECT TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: files_settings files_settings_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY files_settings_update ON public.files_settings FOR UPDATE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: files_versions; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.files_versions ENABLE ROW LEVEL SECURITY;

--
-- Name: files_versions files_versions_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY files_versions_delete ON public.files_versions FOR DELETE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: files_versions files_versions_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY files_versions_insert ON public.files_versions FOR INSERT TO appstdio_app WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: files_versions files_versions_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY files_versions_select ON public.files_versions FOR SELECT TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: files_versions files_versions_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY files_versions_update ON public.files_versions FOR UPDATE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: group_labelings; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.group_labelings ENABLE ROW LEVEL SECURITY;

--
-- Name: group_labelings group_labelings_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY group_labelings_delete ON public.group_labelings FOR DELETE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: group_labelings group_labelings_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY group_labelings_insert ON public.group_labelings FOR INSERT TO appstdio_app WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: group_labelings group_labelings_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY group_labelings_select ON public.group_labelings FOR SELECT TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: group_labelings group_labelings_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY group_labelings_update ON public.group_labelings FOR UPDATE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: group_labels; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.group_labels ENABLE ROW LEVEL SECURITY;

--
-- Name: group_labels group_labels_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY group_labels_delete ON public.group_labels FOR DELETE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: group_labels group_labels_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY group_labels_insert ON public.group_labels FOR INSERT TO appstdio_app WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: group_labels group_labels_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY group_labels_select ON public.group_labels FOR SELECT TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: group_labels group_labels_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY group_labels_update ON public.group_labels FOR UPDATE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: group_members; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.group_members ENABLE ROW LEVEL SECURITY;

--
-- Name: group_members group_members_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY group_members_delete ON public.group_members FOR DELETE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: group_members group_members_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY group_members_insert ON public.group_members FOR INSERT TO appstdio_app WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: group_members group_members_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY group_members_select ON public.group_members FOR SELECT TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: group_members group_members_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY group_members_update ON public.group_members FOR UPDATE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: groups; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.groups ENABLE ROW LEVEL SECURITY;

--
-- Name: groups groups_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY groups_delete ON public.groups FOR DELETE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: groups groups_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY groups_insert ON public.groups FOR INSERT TO appstdio_app WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: groups groups_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY groups_select ON public.groups FOR SELECT TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: groups groups_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY groups_update ON public.groups FOR UPDATE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: issues_issues; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.issues_issues ENABLE ROW LEVEL SECURITY;

--
-- Name: issues_issues issues_issues_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY issues_issues_delete ON public.issues_issues FOR DELETE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: issues_issues issues_issues_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY issues_issues_insert ON public.issues_issues FOR INSERT TO appstdio_app WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: issues_issues issues_issues_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY issues_issues_select ON public.issues_issues FOR SELECT TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: issues_issues issues_issues_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY issues_issues_update ON public.issues_issues FOR UPDATE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: issues_priorities; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.issues_priorities ENABLE ROW LEVEL SECURITY;

--
-- Name: issues_priorities issues_priorities_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY issues_priorities_delete ON public.issues_priorities FOR DELETE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: issues_priorities issues_priorities_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY issues_priorities_insert ON public.issues_priorities FOR INSERT TO appstdio_app WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: issues_priorities issues_priorities_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY issues_priorities_select ON public.issues_priorities FOR SELECT TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: issues_priorities issues_priorities_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY issues_priorities_update ON public.issues_priorities FOR UPDATE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: issues_project_priorities; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.issues_project_priorities ENABLE ROW LEVEL SECURITY;

--
-- Name: issues_project_priorities issues_project_priorities_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY issues_project_priorities_delete ON public.issues_project_priorities FOR DELETE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: issues_project_priorities issues_project_priorities_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY issues_project_priorities_insert ON public.issues_project_priorities FOR INSERT TO appstdio_app WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: issues_project_priorities issues_project_priorities_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY issues_project_priorities_select ON public.issues_project_priorities FOR SELECT TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: issues_project_priorities issues_project_priorities_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY issues_project_priorities_update ON public.issues_project_priorities FOR UPDATE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: issues_project_statuses; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.issues_project_statuses ENABLE ROW LEVEL SECURITY;

--
-- Name: issues_project_statuses issues_project_statuses_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY issues_project_statuses_delete ON public.issues_project_statuses FOR DELETE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: issues_project_statuses issues_project_statuses_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY issues_project_statuses_insert ON public.issues_project_statuses FOR INSERT TO appstdio_app WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: issues_project_statuses issues_project_statuses_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY issues_project_statuses_select ON public.issues_project_statuses FOR SELECT TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: issues_project_statuses issues_project_statuses_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY issues_project_statuses_update ON public.issues_project_statuses FOR UPDATE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: issues_settings; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.issues_settings ENABLE ROW LEVEL SECURITY;

--
-- Name: issues_settings issues_settings_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY issues_settings_delete ON public.issues_settings FOR DELETE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: issues_settings issues_settings_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY issues_settings_insert ON public.issues_settings FOR INSERT TO appstdio_app WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: issues_settings issues_settings_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY issues_settings_select ON public.issues_settings FOR SELECT TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: issues_settings issues_settings_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY issues_settings_update ON public.issues_settings FOR UPDATE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: issues_statuses; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.issues_statuses ENABLE ROW LEVEL SECURITY;

--
-- Name: issues_statuses issues_statuses_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY issues_statuses_delete ON public.issues_statuses FOR DELETE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: issues_statuses issues_statuses_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY issues_statuses_insert ON public.issues_statuses FOR INSERT TO appstdio_app WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: issues_statuses issues_statuses_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY issues_statuses_select ON public.issues_statuses FOR SELECT TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: issues_statuses issues_statuses_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY issues_statuses_update ON public.issues_statuses FOR UPDATE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: operators; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.operators ENABLE ROW LEVEL SECURITY;

--
-- Name: project_visits; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.project_visits ENABLE ROW LEVEL SECURITY;

--
-- Name: project_visits project_visits_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY project_visits_delete ON public.project_visits FOR DELETE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: project_visits project_visits_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY project_visits_insert ON public.project_visits FOR INSERT TO appstdio_app WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: project_visits project_visits_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY project_visits_select ON public.project_visits FOR SELECT TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: project_visits project_visits_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY project_visits_update ON public.project_visits FOR UPDATE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: projects; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.projects ENABLE ROW LEVEL SECURITY;

--
-- Name: projects projects_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY projects_delete ON public.projects FOR DELETE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: projects projects_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY projects_insert ON public.projects FOR INSERT TO appstdio_app WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: projects projects_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY projects_select ON public.projects FOR SELECT TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: projects projects_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY projects_update ON public.projects FOR UPDATE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: tenant_settings; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.tenant_settings ENABLE ROW LEVEL SECURITY;

--
-- Name: tenant_settings tenant_settings_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_settings_delete ON public.tenant_settings FOR DELETE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: tenant_settings tenant_settings_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_settings_insert ON public.tenant_settings FOR INSERT TO appstdio_app WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: tenant_settings tenant_settings_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_settings_select ON public.tenant_settings FOR SELECT TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: tenant_settings tenant_settings_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_settings_update ON public.tenant_settings FOR UPDATE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: tenant_user_labelings; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.tenant_user_labelings ENABLE ROW LEVEL SECURITY;

--
-- Name: tenant_user_labelings tenant_user_labelings_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_user_labelings_delete ON public.tenant_user_labelings FOR DELETE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: tenant_user_labelings tenant_user_labelings_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_user_labelings_insert ON public.tenant_user_labelings FOR INSERT TO appstdio_app WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: tenant_user_labelings tenant_user_labelings_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_user_labelings_select ON public.tenant_user_labelings FOR SELECT TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: tenant_user_labelings tenant_user_labelings_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_user_labelings_update ON public.tenant_user_labelings FOR UPDATE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: tenant_user_labels; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.tenant_user_labels ENABLE ROW LEVEL SECURITY;

--
-- Name: tenant_user_labels tenant_user_labels_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_user_labels_delete ON public.tenant_user_labels FOR DELETE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: tenant_user_labels tenant_user_labels_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_user_labels_insert ON public.tenant_user_labels FOR INSERT TO appstdio_app WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: tenant_user_labels tenant_user_labels_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_user_labels_select ON public.tenant_user_labels FOR SELECT TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: tenant_user_labels tenant_user_labels_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_user_labels_update ON public.tenant_user_labels FOR UPDATE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: tenant_users; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.tenant_users ENABLE ROW LEVEL SECURITY;

--
-- Name: tenant_users tenant_users_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_users_delete ON public.tenant_users FOR DELETE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: tenant_users tenant_users_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_users_insert ON public.tenant_users FOR INSERT TO appstdio_app WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: tenant_users tenant_users_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_users_select ON public.tenant_users FOR SELECT TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- Name: tenant_users tenant_users_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_users_update ON public.tenant_users FOR UPDATE TO appstdio_app USING ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.tenant_id'::text, true), ''::text))::uuid));


--
-- PostgreSQL database dump complete
--

SET search_path TO "$user", public;

INSERT INTO "schema_migrations" (version) VALUES
('20261223100000'),
('20261221100000'),
('20261215110000'),
('20261215100000'),
('20261210090000'),
('20261128100000'),
('20261127100000'),
('20261124100000'),
('20261120100000'),
('20261118100000'),
('20261111100000'),
('20261110100000'),
('20261106120000'),
('20261106110000'),
('20261106100000'),
('20261103100000'),
('20261030100000'),
('20261026100000'),
('20261022100000'),
('20261021120000'),
('20261012100000'),
('20261012064301'),
('20261006100000'),
('20261005120000'),
('20260929110000'),
('20260929100100'),
('20260929100000'),
('20260928100200'),
('20260928100100'),
('20260928100000'),
('20260910110100'),
('20260910110000'),
('20260909120000'),
('20260904220000'),
('20260904210300'),
('20260904210200'),
('20260904210100'),
('20260904210000');


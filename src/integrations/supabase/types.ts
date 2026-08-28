export type Json =
  | string
  | number
  | boolean
  | null
  | { [key: string]: Json | undefined }
  | Json[]

export type Database = {
  // Allows to automatically instantiate createClient with right options
  // instead of createClient<Database, { PostgrestVersion: 'XX' }>(URL, KEY)
  __InternalSupabase: {
    PostgrestVersion: "14.5"
  }
  public: {
    Tables: {
      api_cache: {
        Row: {
          cache_key: string
          cost: number
          created_at: string
          endpoint: string
          expires_at: string
          params_hash: string
          response: Json
        }
        Insert: {
          cache_key: string
          cost?: number
          created_at?: string
          endpoint: string
          expires_at: string
          params_hash: string
          response: Json
        }
        Update: {
          cache_key?: string
          cost?: number
          created_at?: string
          endpoint?: string
          expires_at?: string
          params_hash?: string
          response?: Json
        }
        Relationships: []
      }
      api_usage: {
        Row: {
          cached: boolean
          cost: number
          created_at: string
          endpoint: string
          id: string
          status_code: number | null
          status_message: string | null
        }
        Insert: {
          cached?: boolean
          cost?: number
          created_at?: string
          endpoint: string
          id?: string
          status_code?: number | null
          status_message?: string | null
        }
        Update: {
          cached?: boolean
          cost?: number
          created_at?: string
          endpoint?: string
          id?: string
          status_code?: number | null
          status_message?: string | null
        }
        Relationships: []
      }
      audit_runs: {
        Row: {
          crawl_progress: string | null
          created_at: string
          id: string
          status: string
          summary: Json | null
          target: string
          task_id: string | null
          updated_at: string
        }
        Insert: {
          crawl_progress?: string | null
          created_at?: string
          id?: string
          status?: string
          summary?: Json | null
          target: string
          task_id?: string | null
          updated_at?: string
        }
        Update: {
          crawl_progress?: string | null
          created_at?: string
          id?: string
          status?: string
          summary?: Json | null
          target?: string
          task_id?: string | null
          updated_at?: string
        }
        Relationships: []
      }
      backlinks_snapshots: {
        Row: {
          backlinks: number | null
          captured_at: string
          id: string
          rank: number | null
          referring_domains: number | null
          spam_score: number | null
          summary: Json | null
          target: string
        }
        Insert: {
          backlinks?: number | null
          captured_at?: string
          id?: string
          rank?: number | null
          referring_domains?: number | null
          spam_score?: number | null
          summary?: Json | null
          target: string
        }
        Update: {
          backlinks?: number | null
          captured_at?: string
          id?: string
          rank?: number | null
          referring_domains?: number | null
          spam_score?: number | null
          summary?: Json | null
          target?: string
        }
        Relationships: []
      }
      keywords: {
        Row: {
          competition: number | null
          cpc: number | null
          created_at: string
          data: Json | null
          id: string
          keyword: string
          keyword_difficulty: number | null
          language_code: string
          location_code: number
          project_id: string | null
          search_intent: string | null
          search_volume: number | null
        }
        Insert: {
          competition?: number | null
          cpc?: number | null
          created_at?: string
          data?: Json | null
          id?: string
          keyword: string
          keyword_difficulty?: number | null
          language_code?: string
          location_code?: number
          project_id?: string | null
          search_intent?: string | null
          search_volume?: number | null
        }
        Update: {
          competition?: number | null
          cpc?: number | null
          created_at?: string
          data?: Json | null
          id?: string
          keyword?: string
          keyword_difficulty?: number | null
          language_code?: string
          location_code?: number
          project_id?: string | null
          search_intent?: string | null
          search_volume?: number | null
        }
        Relationships: [
          {
            foreignKeyName: "keywords_project_id_fkey"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
        ]
      }
      projects: {
        Row: {
          created_at: string
          domain: string
          id: string
          language_code: string
          location_code: number
          name: string | null
        }
        Insert: {
          created_at?: string
          domain: string
          id?: string
          language_code?: string
          location_code?: number
          name?: string | null
        }
        Update: {
          created_at?: string
          domain?: string
          id?: string
          language_code?: string
          location_code?: number
          name?: string | null
        }
        Relationships: []
      }
      rank_history: {
        Row: {
          checked_at: string
          domain: string
          id: string
          keyword: string
          language_code: string
          location_code: number
          position: number | null
          project_id: string | null
          serp_features: Json | null
          url: string | null
        }
        Insert: {
          checked_at?: string
          domain: string
          id?: string
          keyword: string
          language_code?: string
          location_code?: number
          position?: number | null
          project_id?: string | null
          serp_features?: Json | null
          url?: string | null
        }
        Update: {
          checked_at?: string
          domain?: string
          id?: string
          keyword?: string
          language_code?: string
          location_code?: number
          position?: number | null
          project_id?: string | null
          serp_features?: Json | null
          url?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "rank_history_project_id_fkey"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
        ]
      }
    }
    Views: {
      [_ in never]: never
    }
    Functions: {
      [_ in never]: never
    }
    Enums: {
      [_ in never]: never
    }
    CompositeTypes: {
      [_ in never]: never
    }
  }
}

type DatabaseWithoutInternals = Omit<Database, "__InternalSupabase">

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, "public">]

export type Tables<
  DefaultSchemaTableNameOrOptions extends
    | keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
        DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])
    : never = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
      DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R
    }
    ? R
    : never
  : DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema["Tables"] &
        DefaultSchema["Views"])
    ? (DefaultSchema["Tables"] &
        DefaultSchema["Views"])[DefaultSchemaTableNameOrOptions] extends {
        Row: infer R
      }
      ? R
      : never
    : never

export type TablesInsert<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I
    }
    ? I
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Insert: infer I
      }
      ? I
      : never
    : never

export type TablesUpdate<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U
    }
    ? U
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Update: infer U
      }
      ? U
      : never
    : never

export type Enums<
  DefaultSchemaEnumNameOrOptions extends
    | keyof DefaultSchema["Enums"]
    | { schema: keyof DatabaseWithoutInternals },
  EnumName extends DefaultSchemaEnumNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"]
    : never = never,
> = DefaultSchemaEnumNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema["Enums"]
    ? DefaultSchema["Enums"][DefaultSchemaEnumNameOrOptions]
    : never

export type CompositeTypes<
  PublicCompositeTypeNameOrOptions extends
    | keyof DefaultSchema["CompositeTypes"]
    | { schema: keyof DatabaseWithoutInternals },
  CompositeTypeName extends PublicCompositeTypeNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"]
    : never = never,
> = PublicCompositeTypeNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"][CompositeTypeName]
  : PublicCompositeTypeNameOrOptions extends keyof DefaultSchema["CompositeTypes"]
    ? DefaultSchema["CompositeTypes"][PublicCompositeTypeNameOrOptions]
    : never

export const Constants = {
  public: {
    Enums: {},
  },
} as const

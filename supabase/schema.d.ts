export type Json = string | number | boolean | null | { [key: string]: Json | undefined } | Json[];

export interface Database {
	graphql_public: {
		Tables: Record<never, never>;
		Views: Record<never, never>;
		Functions: {
			graphql: {
				Args: { extensions?: Json; operationName?: string; query?: string; variables?: Json };
				Returns: Json;
			};
		};
		Enums: Record<never, never>;
		CompositeTypes: Record<never, never>;
	};
	public: {
		Tables: {
			albums: {
				Row: {
					album_type: Database['public']['Enums']['album_type'];
					artist_ids: string[];
					id: string;
					name: string;
					picture_url: string | null;
					release_date: string;
					release_date_precision: Database['public']['Enums']['album_release_date_precision'];
				};
				ComputedFields: never;
				Insert: {
					album_type: Database['public']['Enums']['album_type'];
					artist_ids: string[];
					id: string;
					name: string;
					picture_url?: string | null;
					release_date: string;
					release_date_precision: Database['public']['Enums']['album_release_date_precision'];
				};
				Update: {
					album_type?: Database['public']['Enums']['album_type'];
					artist_ids?: string[];
					id?: string;
					name?: string;
					picture_url?: string | null;
					release_date?: string;
					release_date_precision?: Database['public']['Enums']['album_release_date_precision'];
				};
				Relationships: [];
			};
			artists: {
				Row: {
					genres: string[];
					id: string;
					name: string;
					picture_url: string | null;
				};
				ComputedFields: never;
				Insert: {
					genres: string[];
					id: string;
					name: string;
					picture_url?: string | null;
				};
				Update: {
					genres?: string[];
					id?: string;
					name?: string;
					picture_url?: string | null;
				};
				Relationships: [];
			};
			listener_settings: {
				Row: {
					listener_id: string;
					observed_since: string | null;
					observed_time_zone: string | null;
					time_zone: string | null;
				};
				ComputedFields: never;
				Insert: {
					listener_id: string;
					observed_since?: string | null;
					observed_time_zone?: string | null;
					time_zone?: string | null;
				};
				Update: {
					listener_id?: string;
					observed_since?: string | null;
					observed_time_zone?: string | null;
					time_zone?: string | null;
				};
				Relationships: [];
			};
			pairing_codes: {
				Row: {
					code: string;
					expires_at: string;
					owner_id: string;
				};
				ComputedFields: never;
				Insert: {
					code: string;
					expires_at: string;
					owner_id: string;
				};
				Update: {
					code?: string;
					expires_at?: string;
					owner_id?: string;
				};
				Relationships: [];
			};
			pairings: {
				Row: {
					one_uuid: string;
					two_uuid: string;
				};
				ComputedFields: never;
				Insert: {
					one_uuid: string;
					two_uuid: string;
				};
				Update: {
					one_uuid?: string;
					two_uuid?: string;
				};
				Relationships: [];
			};
			plays: {
				Row: {
					id: string;
					played_date_time: string;
					spotify_played_context_uri: string | null;
					track_id: string;
					user_id: string;
				};
				ComputedFields: never;
				Insert: {
					id?: string;
					played_date_time: string;
					spotify_played_context_uri?: string | null;
					track_id: string;
					user_id: string;
				};
				Update: {
					id?: string;
					played_date_time?: string;
					spotify_played_context_uri?: string | null;
					track_id?: string;
					user_id?: string;
				};
				Relationships: [
					{
						foreignKeyName: 'plays_track_id_fkey';
						columns: ['track_id'];
						isOneToOne: false;
						referencedRelation: 'tracks';
						referencedColumns: ['id'];
					}
				];
			};
			tracks: {
				Row: {
					album_id: string;
					artist_ids: string[];
					disc_number: number;
					duration_ms: number;
					explicit: boolean;
					id: string;
					name: string;
					track_number: number;
				};
				ComputedFields: never;
				Insert: {
					album_id: string;
					artist_ids: string[];
					disc_number: number;
					duration_ms: number;
					explicit: boolean;
					id: string;
					name: string;
					track_number: number;
				};
				Update: {
					album_id?: string;
					artist_ids?: string[];
					disc_number?: number;
					duration_ms?: number;
					explicit?: boolean;
					id?: string;
					name?: string;
					track_number?: number;
				};
				Relationships: [
					{
						foreignKeyName: 'tracks_album_id_fkey';
						columns: ['album_id'];
						isOneToOne: false;
						referencedRelation: 'albums';
						referencedColumns: ['id'];
					}
				];
			};
		};
		Views: Record<never, never>;
		Functions: {
			delete_account: { Args: Record<PropertyKey, never>; Returns: undefined };
			get_listener_settings: {
				Args: Record<PropertyKey, never>;
				Returns: Database['public']['CompositeTypes']['listener_settings_result'];
				SetofOptions: {
					from: '*';
					to: 'listener_settings_result';
					isOneToOne: true;
					isSetofReturn: false;
				};
			};
			get_listening_time: {
				Args: { range_days: number; viewer_time_zone: string };
				Returns: {
					buckets: Database['public']['CompositeTypes']['listening_time_point'][];
					partner_total_duration_ms: number;
					resolved_bucket_size: Database['public']['Enums']['listening_time_bucket'];
					user_total_duration_ms: number;
				}[];
			};
			get_or_create_pairing_code: {
				Args: Record<PropertyKey, never>;
				Returns: {
					code: string;
					expires_at: string;
					owner_id: string;
				};
				SetofOptions: {
					from: '*';
					to: 'pairing_codes';
					isOneToOne: true;
					isSetofReturn: false;
				};
			};
			get_partner_profile: {
				Args: Record<PropertyKey, never>;
				Returns: Database['public']['CompositeTypes']['profile'];
				SetofOptions: {
					from: '*';
					to: 'profile';
					isOneToOne: true;
					isSetofReturn: false;
				};
			};
			get_server_route_context: {
				Args: { skip_play_refresh: boolean };
				Returns: Database['public']['CompositeTypes']['server_route_context'];
				SetofOptions: {
					from: '*';
					to: 'server_route_context';
					isOneToOne: true;
					isSetofReturn: false;
				};
			};
			get_timeline: {
				Args: { before_id: string; before_time: string; range_days: number };
				Returns: {
					artist_names: string[];
					occurred_at: string;
					participants: Database['public']['Enums']['timeline_participants'];
					picture_url: string;
					play_id: string;
					song_name: string;
				}[];
			};
			get_top_albums: {
				Args: { range_days: number };
				Returns: {
					id: string;
					name: string;
					partner_plays: number;
					partner_rank: number;
					picture_url: string;
					user_plays: number;
					user_rank: number;
				}[];
			};
			get_top_artists: {
				Args: { range_days: number };
				Returns: {
					id: string;
					name: string;
					partner_plays: number;
					partner_rank: number;
					picture_url: string;
					user_plays: number;
					user_rank: number;
				}[];
			};
			get_top_genres: {
				Args: { range_days: number };
				Returns: {
					name: string;
					partner_plays: number;
					partner_rank: number;
					user_plays: number;
					user_rank: number;
				}[];
			};
			get_top_songs: {
				Args: { range_days: number };
				Returns: {
					partner_plays: number;
					partner_rank: number;
					track: Database['public']['CompositeTypes']['top_songs_track'];
					user_plays: number;
					user_rank: number;
				}[];
			};
			observe_listener_time_zone: {
				Args: { known_time_zone: string; listener_time_zone: string };
				Returns: Database['public']['Enums']['listening_time_zone_action'];
			};
			pair_with_code: { Args: { pairing_code: string }; Returns: undefined };
			process_spotify_refresh_token: { Args: { refresh_token: string }; Returns: boolean };
			read_plays_for_user_if_needed: { Args: Record<PropertyKey, never>; Returns: boolean };
			set_listener_time_zone: { Args: { listener_time_zone: string }; Returns: undefined };
			unpair_partner: { Args: { partner_id: string }; Returns: undefined };
		};
		Enums: {
			album_release_date_precision: 'year' | 'month' | 'day';
			album_type: 'album' | 'single' | 'compilation';
			listening_time_bucket: 'day' | 'month' | 'year';
			listening_time_zone_action: 'refresh' | 'suggest' | 'unsupported' | 'unchanged';
			timeline_participants: 'you' | 'partner' | 'both';
		};
		CompositeTypes: {
			listener_settings_result: {
				time_zone: string | null;
				supported_time_zones: string[] | null;
			};
			listening_time_point: {
				bucket: string | null;
				user_duration_ms: number | null;
				partner_duration_ms: number | null;
			};
			profile: {
				id: string | null;
				name: string | null;
				spotify_id: string | null;
				picture_url: string | null;
			};
			server_route_context: {
				partner_profile: Database['public']['CompositeTypes']['profile'] | null;
				play_refresh_needed: boolean | null;
				saved_listening_time_zone: string | null;
			};
			top_songs_album: {
				id: string | null;
				name: string | null;
				picture_url: string | null;
			};
			top_songs_artist: {
				id: string | null;
				name: string | null;
			};
			top_songs_track: {
				id: string | null;
				name: string | null;
				album: Database['public']['CompositeTypes']['top_songs_album'] | null;
				artists: Database['public']['CompositeTypes']['top_songs_artist'][] | null;
			};
		};
	};
}

type DatabaseWithoutInternals = Omit<Database, '__InternalSupabase'>;

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, 'public'>];

export type Tables<
	DefaultSchemaTableNameOrOptions extends
		| keyof (DefaultSchema['Tables'] & DefaultSchema['Views'])
		| { schema: keyof DatabaseWithoutInternals },
	TableName extends (DefaultSchemaTableNameOrOptions extends {
		schema: keyof DatabaseWithoutInternals;
	}
		? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions['schema']]['Tables'] &
				DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions['schema']]['Views'])
		: never) = never
> = DefaultSchemaTableNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
	? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions['schema']]['Tables'] &
			DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions['schema']]['Views'])[TableName] extends {
			Row: infer R;
		}
		? R
		: never
	: DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema['Tables'] & DefaultSchema['Views'])
		? (DefaultSchema['Tables'] & DefaultSchema['Views'])[DefaultSchemaTableNameOrOptions] extends {
				Row: infer R;
			}
			? R
			: never
		: never;

export type TablesInsert<
	DefaultSchemaTableNameOrOptions extends
		keyof DefaultSchema['Tables'] | { schema: keyof DatabaseWithoutInternals },
	TableName extends (DefaultSchemaTableNameOrOptions extends {
		schema: keyof DatabaseWithoutInternals;
	}
		? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions['schema']]['Tables']
		: never) = never
> = DefaultSchemaTableNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
	? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions['schema']]['Tables'][TableName] extends {
			Insert: infer I;
		}
		? I
		: never
	: DefaultSchemaTableNameOrOptions extends keyof DefaultSchema['Tables']
		? DefaultSchema['Tables'][DefaultSchemaTableNameOrOptions] extends {
				Insert: infer I;
			}
			? I
			: never
		: never;

export type TablesUpdate<
	DefaultSchemaTableNameOrOptions extends
		keyof DefaultSchema['Tables'] | { schema: keyof DatabaseWithoutInternals },
	TableName extends (DefaultSchemaTableNameOrOptions extends {
		schema: keyof DatabaseWithoutInternals;
	}
		? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions['schema']]['Tables']
		: never) = never
> = DefaultSchemaTableNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
	? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions['schema']]['Tables'][TableName] extends {
			Update: infer U;
		}
		? U
		: never
	: DefaultSchemaTableNameOrOptions extends keyof DefaultSchema['Tables']
		? DefaultSchema['Tables'][DefaultSchemaTableNameOrOptions] extends {
				Update: infer U;
			}
			? U
			: never
		: never;

export type Enums<
	DefaultSchemaEnumNameOrOptions extends
		keyof DefaultSchema['Enums'] | { schema: keyof DatabaseWithoutInternals },
	EnumName extends (DefaultSchemaEnumNameOrOptions extends {
		schema: keyof DatabaseWithoutInternals;
	}
		? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions['schema']]['Enums']
		: never) = never
> = DefaultSchemaEnumNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
	? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions['schema']]['Enums'][EnumName]
	: DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema['Enums']
		? DefaultSchema['Enums'][DefaultSchemaEnumNameOrOptions]
		: never;

export type CompositeTypes<
	PublicCompositeTypeNameOrOptions extends
		keyof DefaultSchema['CompositeTypes'] | { schema: keyof DatabaseWithoutInternals },
	CompositeTypeName extends (PublicCompositeTypeNameOrOptions extends {
		schema: keyof DatabaseWithoutInternals;
	}
		? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions['schema']]['CompositeTypes']
		: never) = never
> = PublicCompositeTypeNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
	? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions['schema']]['CompositeTypes'][CompositeTypeName]
	: PublicCompositeTypeNameOrOptions extends keyof DefaultSchema['CompositeTypes']
		? DefaultSchema['CompositeTypes'][PublicCompositeTypeNameOrOptions]
		: never;

export const Constants = {
	graphql_public: {
		Enums: {}
	},
	public: {
		Enums: {
			album_release_date_precision: ['year', 'month', 'day'],
			album_type: ['album', 'single', 'compilation'],
			listening_time_bucket: ['day', 'month', 'year'],
			listening_time_zone_action: ['refresh', 'suggest', 'unsupported', 'unchanged'],
			timeline_participants: ['you', 'partner', 'both']
		}
	}
} as const;

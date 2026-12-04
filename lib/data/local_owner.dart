/// Owner id used for local-only data while no account is signed in.
///
/// Supabase user ids are UUIDs, so this sentinel cannot collide with one.
const String localOwnerId = 'local';

//! Discord Rich Presence while the title runs (after Neptune's `discord.rs`): "Playing GTA VI"
//! with the logo, "Grand Theft Auto VI", the preset and the time played, through the Discord
//! client's own pipe on this PC (`\\.\pipe\discord-ipc-N`). Nothing happens if Discord is not
//! running; it is found again if Discord starts later.
//!
//! - `VICTORY_DISCORD=0` turns it off.
//! - `VICTORY_DISCORD_APP`: another Discord application id. The name Discord shows after
//!   "Playing" is that application's name (the default one is called "GTA VI").
//! - `VICTORY_DISCORD_IMAGE`: the large picture, an art asset's name or an https address (the
//!   default application's own icon by default, "logo" with another application).
//! - `VICTORY_DISCORD_STATE`: the second line (the launcher puts the preset there).

use std::io::{Read, Write};
use std::time::{Duration, SystemTime, UNIX_EPOCH};

/// The application the presence is shown under (Neptune's, named "GTA VI").
const APPLICATION: &str = "1575009406737846333";
/// That application's icon, the GTA VI logo.
const ICON: &str = "https://cdn.discordapp.com/app-icons/1575009406737846333/77e48eca10cf612c3c881181c84f6a2f.png?size=512";

/// One frame of Discord's local protocol: the operation, the length, the JSON.
fn frame(op: u32, json: &str) -> Vec<u8> {
    let mut bytes = Vec::with_capacity(8 + json.len());
    bytes.extend_from_slice(&op.to_le_bytes());
    bytes.extend_from_slice(&(json.len() as u32).to_le_bytes());
    bytes.extend_from_slice(json.as_bytes());
    bytes
}

/// A JSON string's inside.
fn escape(text: &str) -> String {
    text.chars()
        .filter(|c| !c.is_control())
        .flat_map(|c| match c {
            '"' | '\\' => vec!['\\', c],
            _ => vec![c],
        })
        .collect()
}

/// Reads one frame's answer and drops it (the client answers every frame).
fn answer(pipe: &mut std::fs::File) -> std::io::Result<()> {
    let mut head = [0u8; 8];
    pipe.read_exact(&mut head)?;
    let len = u32::from_le_bytes([head[4], head[5], head[6], head[7]]) as usize;
    let mut body = vec![0u8; len.min(1 << 16)];
    pipe.read_exact(&mut body)
}

/// The SET_ACTIVITY command.
fn activity(pid: u32, started: u64, image: &str, state: &str) -> String {
    format!(
        r#"{{"cmd":"SET_ACTIVITY","args":{{"pid":{pid},"activity":{{"details":"Grand Theft Auto VI","state":"{}","timestamps":{{"start":{started}}},"assets":{{"large_image":"{}","large_text":"Grand Theft Auto VI"}}}}}},"nonce":"victory-{started}"}}"#,
        escape(state),
        escape(image)
    )
}

/// Connects to the first Discord pipe there is and sets the activity; the pipe is returned
/// open, since the activity lasts only as long as the connection.
fn connect(application: &str, command: &str) -> Option<std::fs::File> {
    for n in 0..10 {
        let path = format!(r"\\.\pipe\discord-ipc-{n}");
        let Ok(mut pipe) = std::fs::OpenOptions::new().read(true).write(true).open(&path) else {
            continue;
        };
        let hello = format!(r#"{{"v":1,"client_id":"{}"}}"#, escape(application));
        if pipe.write_all(&frame(0, &hello)).is_err() || answer(&mut pipe).is_err() {
            continue;
        }
        if pipe.write_all(&frame(1, command)).is_ok() && answer(&mut pipe).is_ok() {
            return Some(pipe);
        }
    }
    None
}

/// Starts the presence on a thread of its own, for as long as the process lives.
pub fn start() {
    let var = |name| std::env::var(name).ok().filter(|v: &String| !v.trim().is_empty());
    if var("VICTORY_DISCORD").is_some_and(|v| v.trim() == "0") {
        return;
    }
    let own = var("VICTORY_DISCORD_APP");
    let image = var("VICTORY_DISCORD_IMAGE").unwrap_or_else(|| if own.is_some() { "logo" } else { ICON }.to_owned());
    let application = own.unwrap_or_else(|| APPLICATION.to_owned());
    let state = var("VICTORY_DISCORD_STATE").unwrap_or_else(|| "In game".to_owned());
    let started = SystemTime::now().duration_since(UNIX_EPOCH).map_or(0, |d| d.as_secs());
    let command = activity(std::process::id(), started, &image, &state);
    let _ = std::thread::Builder::new().name("victory-discord".into()).spawn(move || {
        loop {
            // Held while it answers; looked for again if Discord was closed or is started later.
            if let Some(mut pipe) = connect(&application, &command) {
                eprintln!("Discord Rich Presence set (application {application})");
                let mut byte = [0u8; 1];
                while pipe.read(&mut byte).is_ok_and(|n| n > 0) {}
            }
            std::thread::sleep(Duration::from_secs(20));
        }
    });
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_activity_is_json_with_the_state_escaped() {
        let json = activity(7, 100, "logo", r#"Preset "Max" \ 4x"#);
        assert!(json.contains(r#""state":"Preset \"Max\" \\ 4x""#));
        assert!(json.contains(r#""large_image":"logo""#));
        assert!(json.contains(r#""pid":7"#));
    }
}

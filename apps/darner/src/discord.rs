//! Discord Rich Presence while the title runs (after Neptune's `discord.rs`, as the Winning - HxG
//! Build had it): "Playing GTA VI" with the logo, "Grand Theft Auto VI", the time played and the
//! frame rate, through the Discord client's own pipe on this PC (`\\.\pipe\discord-ipc-N`). The
//! second line is the frames rendered a second and, with frame generation on, those shown:
//! "38 fps rendered, 76 with frame gen (2x)". It is made again every 15 seconds (Discord's limit).
//! Nothing happens if Discord is not running; it is found again if Discord starts later.
//!
//! - `DARNER_DISCORD=0` turns it off (F1: DISCORD PRESENCE).
//! - `DARNER_DISCORD_APP`: another Discord application id. The name Discord shows after
//!   "Playing" is that application's name (the default one is called "GTA VI").
//! - `DARNER_DISCORD_IMAGE`: the large picture, an art asset's name or an https address (the
//!   default application's own icon by default, "logo" with another application).
//! - `DARNER_DISCORD_STATE`: shown when the large picture is pointed at (the launcher puts the
//!   preset there).

use std::io::{Read, Write};
use std::time::{Duration, SystemTime, UNIX_EPOCH};

/// The application the presence is shown under (Neptune's, named "GTA VI").
const APPLICATION: &str = "1575009406737846333";
/// That application's icon, the GTA VI logo.
const ICON: &str = "https://cdn.discordapp.com/app-icons/1575009406737846333/77e48eca10cf612c3c881181c84f6a2f.png?size=512";
/// Discord takes one new activity every 15 seconds.
const EVERY: Duration = Duration::from_secs(15);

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

/// The second line: the frames rendered a second and, with frame generation, those shown.
fn state_text(fps: Option<(f64, u32)>) -> String {
    match fps {
        None => "Loading".to_owned(),
        Some((rendered, per)) if per >= 2 => {
            format!("{rendered:.0} fps rendered, {:.0} with frame gen ({per}x)", rendered * f64::from(per))
        }
        Some((rendered, _)) => format!("{rendered:.0} fps"),
    }
}

/// The SET_ACTIVITY command.
fn activity(pid: u32, started: u64, image: &str, state: &str, hover: &str, n: u32) -> String {
    format!(
        r#"{{"cmd":"SET_ACTIVITY","args":{{"pid":{pid},"activity":{{"details":"Grand Theft Auto VI","state":"{}","timestamps":{{"start":{started}}},"assets":{{"large_image":"{}","large_text":"{}"}}}}}},"nonce":"darner-{started}-{n}"}}"#,
        escape(state),
        escape(image),
        escape(hover)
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
    if var("DARNER_DISCORD").is_some_and(|v| v.trim() == "0") {
        return;
    }
    let own = var("DARNER_DISCORD_APP");
    let image = var("DARNER_DISCORD_IMAGE").unwrap_or_else(|| if own.is_some() { "logo" } else { ICON }.to_owned());
    let application = own.unwrap_or_else(|| APPLICATION.to_owned());
    let hover = match var("DARNER_DISCORD_STATE") {
        Some(preset) => format!("Winning - HxG Build: {preset}"),
        None => "Winning - HxG Build".to_owned(),
    };
    let started = SystemTime::now().duration_since(UNIX_EPOCH).map_or(0, |d| d.as_secs());
    let pid = std::process::id();
    let _ = std::thread::Builder::new().name("darner-discord".into()).spawn(move || {
        let mut n = 0u32;
        loop {
            let now = |n| activity(pid, started, &image, &state_text(darner_hle::presence_fps()), &hover, n);
            // Held while it answers; looked for again if Discord was closed or is started later.
            if let Some(mut pipe) = connect(&application, &now(n)) {
                eprintln!("Discord Rich Presence set (application {application})");
                loop {
                    std::thread::sleep(EVERY);
                    n += 1;
                    if pipe.write_all(&frame(1, &now(n))).is_err() || answer(&mut pipe).is_err() {
                        break;
                    }
                }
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
        let json = activity(7, 100, "logo", r#"Preset "Max" \ 4x"#, "Winning", 3);
        assert!(json.contains(r#""state":"Preset \"Max\" \\ 4x""#));
        assert!(json.contains(r#""large_image":"logo""#));
        assert!(json.contains(r#""pid":7"#));
        assert!(json.contains(r#""nonce":"darner-100-3""#));
    }

    #[test]
    fn the_state_says_the_rendered_and_the_shown_frame_rate() {
        assert_eq!(state_text(None), "Loading");
        assert_eq!(state_text(Some((59.6, 1))), "60 fps");
        assert_eq!(state_text(Some((38.4, 2))), "38 fps rendered, 77 with frame gen (2x)");
        assert_eq!(state_text(Some((20.0, 4))), "20 fps rendered, 80 with frame gen (4x)");
    }
}

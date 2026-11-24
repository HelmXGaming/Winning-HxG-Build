//! Plays a recorded XInput trace through the guest's first gamepad slot.

use std::sync::LazyLock;
use std::time::{Duration, Instant};

use windows_sys::Win32::UI::Input::XboxController::XINPUT_GAMEPAD;

use super::{PadState, host::convert};

const HEADER: &str = "ms,slot,buttons,left_trigger,right_trigger,left_x,left_y,right_x,right_y";

pub(super) struct Replay {
    started: Instant,
    events: Vec<(Duration, PadState)>,
}

impl Replay {
    fn parse(text: &str) -> Result<Self, String> {
        let mut lines = text.lines();
        if lines.next() != Some(HEADER) {
            return Err("unexpected controller trace header".into());
        }
        let mut events = Vec::new();
        for (index, line) in lines.enumerate() {
            let fields: Vec<_> = line.split(',').collect();
            let [ms, slot, buttons, lt, rt, lx, ly, rx, ry] = fields.as_slice() else {
                return Err(format!("expected nine fields on line {}", index + 2));
            };
            let invalid = || format!("invalid controller value on line {}", index + 2);
            let timestamp = Duration::from_millis(ms.parse().map_err(|_| invalid())?);
            if !matches!(*slot, "0" | "1" | "2" | "3") {
                return Err(invalid());
            }
            if events
                .last()
                .is_some_and(|(previous, _)| *previous > timestamp)
            {
                return Err(format!("timestamps go backward on line {}", index + 2));
            }
            let pad = XINPUT_GAMEPAD {
                wButtons: buttons.parse().map_err(|_| invalid())?,
                bLeftTrigger: lt.parse().map_err(|_| invalid())?,
                bRightTrigger: rt.parse().map_err(|_| invalid())?,
                sThumbLX: lx.parse().map_err(|_| invalid())?,
                sThumbLY: ly.parse().map_err(|_| invalid())?,
                sThumbRX: rx.parse().map_err(|_| invalid())?,
                sThumbRY: ry.parse().map_err(|_| invalid())?,
            };
            events.push((timestamp, convert(&pad)));
        }
        let Some(&(last, _)) = events.last() else {
            return Err("controller trace is empty".into());
        };
        // Release every control even if recording ended during a press.
        events.push((
            last.saturating_add(Duration::from_millis(250)),
            PadState::default(),
        ));
        Ok(Self {
            started: Instant::now(),
            events,
        })
    }

    fn at(&self, elapsed: Duration) -> PadState {
        let count = self.events.partition_point(|(time, _)| *time <= elapsed);
        count
            .checked_sub(1)
            .map_or_else(PadState::default, |index| self.events[index].1)
    }

    pub(super) fn current(&self) -> PadState {
        self.at(self.started.elapsed())
    }
}

pub(super) fn configured() -> Option<&'static Replay> {
    static REPLAY: LazyLock<Option<Replay>> = LazyLock::new(|| {
        let path = std::path::PathBuf::from(std::env::var_os("VICTORY_PAD_REPLAY")?);
        let result = std::fs::read_to_string(&path)
            .map_err(|error| error.to_string())
            .and_then(|text| Replay::parse(&text));
        match result {
            Ok(replay) => {
                tracing::info!(path = %path.display(), "controller replay armed");
                Some(replay)
            }
            Err(error) => {
                tracing::error!(path = %path.display(), %error, "controller replay unavailable");
                None
            }
        }
    });
    REPLAY.as_ref()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn replays_buttons_and_analog_controls_at_their_recorded_times() {
        let replay = Replay::parse(&format!(
            "{HEADER}\n100,0,4096,255,0,0,-32768,0,32767\n200,0,0,0,128,0,0,0,0\n"
        ))
        .unwrap();
        let at = |ms| replay.at(Duration::from_millis(ms));
        assert_eq!(at(99), PadState::default());
        assert_eq!(at(100).buttons, super::super::A);
        assert_eq!(at(150).left_trigger, 1.0);
        assert_eq!(at(150).left_y, -1.0);
        assert_eq!(at(150).right_y, 1.0);
        assert_eq!(at(200).right_trigger, 128.0 / 255.0);
        assert_eq!(at(450), PadState::default());
    }

    #[test]
    fn rejects_out_of_order_samples() {
        let trace = format!("{HEADER}\n200,0,0,0,0,0,0,0,0\n100,0,0,0,0,0,0,0,0\n");
        assert!(Replay::parse(&trace).is_err());
    }
}

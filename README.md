# Timeless for Omarchy

A top with a time machine in the Omarchy bar: what this computer is doing
now, every two seconds, and what it was doing at any moment
[timeless-acct](https://github.com/awksedgreep/timeless-acct) has recorded.

- **Units, Processes, Jobs, Exits**, sorted and searched
- **A timeline** to click or drag along, with a mark where a process ended
  badly: red for a fault, grey for one that was killed
- **A switch** that starts and stops recording

## Needs

- Omarchy 4 with the Quickshell shell
- A `timeless-acct` with the `feed` command, on the `PATH` or set in the
  widget's settings
- For history and the switch, its service: `sudo dist/install.sh` in
  timeless-acct, then log out and in, so that you may read what it records

Without the service, the panel still shows now.

## Install

The plugin is a folder named for its id:

```sh
ln -s "$PWD" ~/.config/omarchy/plugins/awksedgreep.timeless-acct
omarchy plugin validate "$PWD"
omarchy bar put awksedgreep.timeless-acct --section right
```

Through a link, saving a file does not reload the plugin:
`omarchy restart shell` does. `omarchy plugin validate` takes the folder
itself, and not the link to it.

## Keys

| key | |
|---|---|
| `←` `→` | one sample back, forward |
| `,` `.` / `<` `>` / `[` `]` / `{` `}` | a minute / ten / an hour / a day |
| `n` | now |
| `-` `+` | a longer stretch of the timeline, a shorter |
| `1` to `4` | the view |
| `↑` `↓`, `enter` | the row; open it: a unit's processes, the moment of an exit or a job |
| `s`, `/` | sort, search |
| `r` | start or stop recording |
| `esc` | back: from the search, the unit, the past, then close |

## Good to know

- Nothing is read while the panel is closed, but whether the service is
  running, every 30 seconds.
- Starting and stopping is `systemctl start` and `stop`, and asks for your
  password. It does not enable or disable the service: one that is enabled
  starts again at the next boot.
- The store is up to a minute behind, so going back from now lands on the
  last moment it has.
- Exits and jobs are shown by name. Full command lines can be turned on in
  the widget's settings; they may have passwords and tokens in them.

## Working on it

```sh
node --test tests/*.test.js
omarchy agent look plugin "$PWD"
```

`Feed.qml` runs `timeless-acct feed` and the service's switch, `View.qml` is
the panel, `Model.js` is what can be tested without a screen.

# Dotfiles

Personal tooling and configuration. Terms below belong to the tools that model
a domain of their own; general dotfiles/rcm vocabulary lives in `AGENTS.md`.

## Language

### Transcripts (`vtt2md`)

**Transcript**:
A WebVTT file recording who said what, and when, during a call.
_Avoid_: subtitles, captions, VTT (as a noun for the content)

**Cue**:
One timed block of a Transcript: a start, an end, and text, optionally tagged with a Speaker.
_Avoid_: line, segment, caption

**Speaker**:
The person a Cue is attributed to, by name as the Transcript gives it.
_Avoid_: voice, participant (except in the output header), author

**Turn**:
A maximal run of consecutive Cues by the same Speaker — one person talking until someone else does.
_Avoid_: utterance, block, message

**Paragraph**:
A part of a Turn, ended by a long pause or, once it has grown long, by the next sentence end; it carries no Speaker label of its own.
_Avoid_: chunk, section

**Backchannel**:
A Turn consisting only of a brief acknowledgement ("Ja.", "Mhm", "Okay") that does not take the floor.
_Avoid_: filler, interjection

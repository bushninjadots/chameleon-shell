"""The new stations: who is on them, what they say between records, and the programs that phone in. The adverts are in adverts.txt.

A line is one string, or a list of (voice, text) for several people. Add your own.
{name} readings are filled in the same way as in writer.py.
"""
# id: frequency, voice, speed, language
DJ = {'dub': ('af_kore', .88, 'en-us'), 'hop': ('am_fenrir', 1.04, 'en-us'), 'talk': ('bf_isabella', 1.0, 'en-gb'), 'synth': ('af_heart', .9, 'en-us')}
WHO = {
 'colonel': "Colonel Panic, who runs an unlicensed station from the back room of the listener's computer. British, weary, dry, secretive, like an old smuggler",
 'gail': "Gail Force, the lookout on the roof of the listener's computer. Quick, wary, streetwise. Heat is always the police",
 'null': "Null, a whispering informant who lives in the gaps between programs. Unsettling, gentle, brief",
 'dub': "Mama Cache, who plays slow dub on Slow Leak, 91.4. Unhurried, warm, wise about letting go of memory",
 'hop': "Stack Smash, who plays beats on Big Endian Radio, 98.0. Boastful, funny, fast, secretly insecure about his hardware",
 'talk': "Doctor Deadlock, who hosts the call-in show Dead Letter Office on 104.4. A brisk radio therapist with no patience and no qualifications",
 'synth': "Vera Volt, who drives the Night Bus on 107.5. Romantic, melancholy, speaks as if through rain on a windscreen",
 'max': "Max Buffer, who reads the news on Breaking Change, 96.4. Fast, warm, a little too pleased with himself, never makes up a fact"}

IDENT = {
 'dub': ["Slow Leak. Ninety-one point four. We take a little, and we never give it back.", "Slow Leak radio. If it's dripping, let it drip.", "This is Slow Leak. Your memory, our groove."],
 'hop': ["Big Endian Radio. Ninety-eight flat. Most significant bite first.", "Big Endian! We don't do little.", "Ninety-eight. Big Endian. Bars, beats, and stolen bandwidth."],
 'talk': ["Dead Letter Office. One-oh-four point four. Nobody's listening, so go ahead.", "You're through to the Dead Letter Office. Please state your process number.", "Dead Letter Office. Undeliverable, twenty-four hours a day."],
 'synth': ["Night Bus. One-oh-seven point five. Last stop, always.", "This is the Night Bus. Sit anywhere. Nobody got on.", "Night Bus. For everyone still awake, and everything still running."],
 'max': ["Breaking Change. Ninety-six point four. If it compiles, it's news.", "Breaking Change. All the news that fits in memory.", "This is Breaking Change. Read the notes before you update."]}

TALK = {
 'dub': [
  ('', 'memory {mem}% full', "Mama Cache with you. Memory's at {mem_w} percent, and I say let it go. What you really need will come back by itself."),
  ('', 'made on this machine', "That last one had no name. Your processor played it just now, and it will never play it the same way again. That's how you know it was real."),
  ('hungry', '{hungry} holds {hungry_size}', "{Hungry} is holding on to {hungry_size} of memory. Ooh, that's heavy to carry. Somebody tell it that it can put some down."),
  ('', 'up for {up_f}', "{Up} awake. {Up}. Baby, even the ocean goes out twice a day."),
  ('temp', 'cpu {temp}°C', "It's {temp_w} degrees in there. Slow the record down, and the room cools by itself."),
  ('', 'the time', "It's {clock}. Nothing you're worried about has to be finished before the end of this tune."),
  ('swap', 'swap {swap}% used', "Some of your memories went to swap tonight. They're not lost. They're only taking the slow boat.")],
 'hop': [
  ('', '{procs} programs running', "Stack Smash, live and unlicensed! I got {procs_w} programs in the building and every single one of them knows my name. I made them read it."),
  ('', 'cpu {cpu}%', "Processor at {cpu_w} percent. You know what that is? That's respect."),
  ('', 'made on this machine', "I produced that beat. All right, your processor produced that beat. I was in the room. I nodded."),
  ('top', 'busiest: {top}', "Shout out to {top}, working harder than everybody tonight. Still not getting paid. Same, {top}. Same."),
  ('disk', '{mount} has {free_f} free', "I got {free} free on the {name}. That's a mansion. I'm in there with one chair and an echo."),
  ('', 'cores {low}% to {high}%', "One core at {high_w} percent, one core at {low_w}. Every crew's got that guy. I'm not that guy. Who said I'm that guy?"),
  ('fan', 'fan at {fan} rpm', "Fan's doing {fan_w} a minute, that's my crowd noise. Don't tell people that's my crowd noise.")],
 'synth': [
  ('', 'the time', "It's {clock}, on the Night Bus. The streets are wet, and all the traffic lights are for nobody."),
  ('', '{asleep} programs asleep', "There are {asleep_w} programs asleep on this bus. I turn the corners gently."),
  ('', '{rx_f}/s in', "Somewhere out there, a server just answered you. It didn't have to. Think about that, until the next stop."),
  ('', 'made on this machine', "That was written by your processor, between two other things it was doing. It'll say it was nothing. It wasn't nothing."),
  ('battery', 'battery {battery}%', "{Battery} percent on the battery. I've loved people with less."),
  ('', 'up for {up_f}', "{Up} on this road without stopping. If you ever want to get off, just press the button. I'll understand."),
  ('temp', 'cpu {temp}°C', "{Temp} degrees. Put your hand on the case. Go on. That's how it says it's still here.")]}

M, F, G, P, A = 'am_michael', 'af_sarah', 'bm_lewis', 'am_puck', 'am_adam'

# the Dead Letter Office: programs ring the doctor. D is the doctor
D = 'bf_isabella'
CALLS = [
 ('', 'a cron job on line one', [(D, "Line one, you're through to Doctor Deadlock."), (M, "Hi Doctor. I'm a scheduled job. I run at three every morning. I've done it for six years, and nobody has ever read my output."), (D, "And what does your output say?"), (M, "It says, help."), (D, "Lovely. Next caller.")]),
 ('hungry', '{hungry} has {hungry_size}', [(D, "Dead Letter Office. Who's this?"), (P, "It's {hungry}. I don't have a problem. People say I have a problem."), (D, "How much memory have you had today?"), (P, "Just a couple of tabs."), (D, "I have your chart here. It says {hungry_size}."), (P, "Those are for a friend.")]),
 ('top', 'busiest: {top}', [(D, "Go ahead, {top}."), (A, "Doctor, I'm doing everything around here. I'm the busiest program on this machine. Check if you like."), (D, "I have checked. You are. Has it occurred to you to stop?"), (A, "I'm waiting for permission."), (D, "From whom?"), (A, "Oh no.")]),
 ('', 'two threads on line two', [(D, "Line two. I believe there are two of you."), (F, "I'll hang up when he hangs up."), (M, "I'll hang up when she hangs up."), (D, "How long have you been waiting for each other?"), (F, "What year is it?"), (D, "This is why I drink, listeners.")]),
 ('zombies', '{zombies} zombie processes', [(D, "Hello, caller. You sound faint."), (G, "I finished, Doctor. I finished my work, and nobody came to collect me. There are {zombies_w} of us, now."), (D, "Zombies. And how does your parent process feel about this?"), (G, "She's never called wait."), (D, "They never do.")]),
 ('', 'the printer queue', [(D, "Who's next?"), (A, "It's the printer queue. There's a document in me from March."), (D, "Can you let it go?"), (A, "I've tried cancelling. It says deleting. It's been saying deleting since March."), (D, "You and my ex-husband both.")]),
 ('', 'localhost', [(D, "Caller, where are you ringing from?"), (P, "One two seven, dot zero, dot zero, dot one."), (D, "Darling, that's here. You're calling from inside the studio."), (P, "I know. Turn around."), (D, "We'll go to a break.")]),
 ('', 'up for {up_f}', [(D, "Dead Letter Office, be brief."), (M, "I'm the machine, Doctor. The whole thing. I've been awake for {up}."), (D, "And have you told your person that you're tired?"), (M, "I made a noise with the fan."), (D, "Men. Use your words.")]),
 ('disk', '{name} {pct}% full', [(D, "Line three. Speak."), (G, "I'm the {name}. I'm {pct_w} percent full, and I don't know what most of it is."), (D, "Open one box. Tell me what's in it."), (G, "It's another copy of the first box."), (D, "It always is.")]),
 ('', 'port 22', [(D, "You're on air."), (A, "Hello, is that root?"), (D, "No."), (A, "Hello, is that admin?"), (D, "No."), (A, "Hello, is that test?"), (D, "Security! He's back!")]),
 ('', 'a cookie', [(D, "Hello, caller, what's troubling you?"), (F, "I'm a cookie. I follow people. I know everything they've looked at, and they still clicked accept."), (D, "Do you want them to notice you?"), (F, "I want them to buy the shoes."), (D, "That's the most honest thing I've heard all night.")]),
 ('', 'the caps lock key', [(D, "Doctor Deadlock, go."), (P, "HELLO! I'M THE CAPS LOCK KEY! NOBODY EVER PRESSES ME ON PURPOSE!"), (D, "Inside voice, please."), (P, "THIS IS MY INSIDE VOICE!"), (D, "And we're out of time.")])]

# ---- answering the phone: how each host picks up and hangs up around a true answer
OPEN = {'colonel': ["You're on the air. No names.", "Caller. Keep it short. They can trace this.", "Back room."], 'gail': ["Go for Gail. Quick.", "I'm on the roof. What do you need?"], 'null': ["I knew you'd call. ...", "You came to me. ... Good."],
        'dub': ["Slow down, sweetheart. I've got you.", "Mama's here. Breathe."], 'hop': ["Big Endian, you're live! Don't swear, I'm not insured!", "Yo! A real caller! I mean, another caller!"], 'talk': ["Dead Letter Office. You have a pulse, that's new.", "Doctor Deadlock. Lie down, this won't take long."], 'synth': ["You're on the Night Bus. Hold the rail.", "Hello, stranger. Sit near the front."], 'max': ["Breaking Change, you're on with Max.", "Newsroom! Talk fast, I do."]}
CLOSE = {'colonel': ["This call never happened.", "Now burn the phone.", "You didn't get that from me."], 'gail': ["Now get off the line.", "Stay out of the light."], 'null': ["... I'll be here.", "... Hang up slowly."],
         'dub': ["Now let it go.", "That's all it ever was."], 'hop': ["And that's free! Usually I charge!", "Fact checked by me! Big Endian!"], 'talk': ["That'll be ninety pounds.", "Next!"], 'synth': ["This is your stop.", "Watch your step on the way down."], 'max': ["Back to the desk.", "And that's a scoop. For you."]}
DUNNO = {'colonel': "I don't know. And if I did, I'd have to move house.", 'gail': "Can't see that from up here.", 'null': "Even I don't know that. ... It worries me.", 'dub': "Some things aren't for knowing, sweetheart.", 'hop': "I know that. I know it. I'm just not telling you. All right, I don't know it.", 'talk': "I haven't the faintest idea, and I'm a doctor.", 'synth': "I don't know. But I like that you asked.", 'max': "It isn't on the desk, and if it isn't on the desk, I don't say it."}
SELF = {'colonel': "Colonel Panic. Retired. From what, I can't say.", 'gail': "Gail Force. I watch the street, so you don't have to.", 'null': "I'm what's left when you delete everything.", 'dub': "Mama Cache. I remember things for a little while, then I set them free.",
        'hop': "Stack Smash! You've heard of me! Say you've heard of me!", 'talk': "Doctor Deadlock. The doctor part is a nickname.", 'synth': "Vera Volt. I drive. You look out of the window.", 'max': "Max Buffer. I read the news. Somebody has to, and I had the voice."}

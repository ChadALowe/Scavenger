// Everything the story says: the pictures at the beginning and the end, the voice on the radio, and the notes people have left.
// Where the notes lie and where the radio speaks is in the area files.

/** A picture with a sentence or two. Its two layers are art/tale-<picture> and, in front, art/tale-<picture>f. */
export interface Slide { picture: number; text: string; /** The name of the game over it. */ title?: boolean; /** Windows light up one after another: the slices of art/tale-<picture>l. */ lights?: boolean }

export const PROLOGUE: Slide[] = [
  { picture: 1, title: true, text: 'Eleven years ago the sea came into the city, and stayed.' },
  { picture: 2, text: 'The ships left. One machine was told to save what was left:\n"Bring back everything of value."' },
  { picture: 3, text: 'It has never stopped. It takes doors, lamps and stoves.\nSo people live in the dark, and keep quiet.' },
  { picture: 4, text: 'Last night it took the pump from Line 4. In three days the station will be under water.\nYou are the one who finds things for this camp. So you are the one who goes.' },
];
export const EPILOGUE: Slide[] = [
  { picture: 5, text: 'The machine stops. Inside it, wrapped in a curtain from the hotel, is the pump. It has been polished.\n"That is enough, Nine," says Ada. "You did everything I asked."' },
  { picture: 6, text: 'You carry it home, past every fire you lit on the way.' },
  { picture: 7, text: 'By evening the pump runs.\nFor the first time in eleven years, Line 4 leaves its lamps on.' },
  { picture: 8, lights: true, text: 'And somebody answers. "Hotel Meridian. We can see your light!"\n"Glasshouse here. We thought we were the last ones."\nOne by one, all over the city, the lamps come on.' },
];
/** Only for those who have read every note. */
export const VISIT: Slide = { picture: 9, text: 'In spring a small boat comes in across the bay, with a lamp.\n"I brought my own chair," says Ada.' };

/** Ada, on the camp's old radio. Each text is one box: two lines of up to about 56 letters. */
export const CALLS = {
  hello: ['Hello? Line 4? This is the harbour light,\non the far side of the bay. My name is Ada.', 'I saw it climb out of your shaft last night,\nwith your pump on its back. It is up there somewhere.'],
  street: ['It went over the hotel, and off along the old high line.\nYou will have to go up. The streets all end in water.'],
  fire: ['A fire, down at the Meridian! Is that you?\nNobody has dared to make a light there in years.', 'Leave it burning. Then I can see how far you are.\nBut do not stay. It comes for everything that shines.'],
  guest: ['I can see the ballroom from here. Eleven years\nI thought the wind was moving that chandelier.'],
  guest2: ['Send those crystals back where they came from.\nOne is enough to bring it down.'],
  checkout: ['It has checked out. Eleven years, and it never\nonce paid for the room.'],
  roofs: ['That is the high line, over there. We used to complain\nwhen the evening train was two minutes late.'],
  line: ['I took this line to work every morning. My desk\nwas in the signal box, at the junction.'],
  desk: ['This is it. My desk is behind that window.\nRead what is on it before you think well of me.'],
  order: ['I should have told you at once. The order was mine.\n"Bring back everything of value." It sounded so clear.', 'I told it to stop, and it would not. Then it brought in\nthe radio mast, and that was all it ever listened to.'],
  begonias: ['He wrote to me once, that gardener. He said\nthey only needed a bigger pot.'],
  begonias2: ['Leave the pot alone. Cut the small flowers off,\nall of them, and the big one has to come down.'],
  sorry: ['I will not tell the gardener.\nI think one of them is still alive. Leave it be.'],
  late: ['There it goes, home for the night.\nEleven years, and it has never once been late.'],
  yard: ['It keeps everything in there, sorted and clean.\nIt is still waiting for somebody to come and sign for it.'],
  nine: ['Nine, this is Ada! Stand down! Nine!', 'It cannot hear me. I am sorry. It is up to you.'],
} satisfies Record<string, string[]>;
export type Call = keyof typeof CALLS;

export interface Note { title: string; text: string }
export const NOTES = {
  rota: { title: 'Pump rota, Line 4', text: 'Mon: Ilse. Tue: Tom. Wed: Ilse again, sorry.\nThu: nobody. The pump is gone.\n\nIf you can walk, help to carry the beds up to the stairs.' },
  hammer: { title: 'Works department, Line 4', text: 'This is the shaft hammer.\nIf the wall is cracked, hit it.\nIf the wall is not cracked, hit it harder.\n\nPut it back when you are done.' },
  door: { title: 'To whoever is looking for us', text: 'It took our front door in the night. Only the door.\nWe sat there until morning and looked at the street.\n\nWe have gone up to the hotel. They still have doors.' },
  guests: { title: 'Hotel Meridian, guest book', text: 'Room 214: Sea view at last. From the lobby.\nRoom 301: We keep the curtains shut now. It looks in.\nRoom 118: Checked out this morning. So did the lift.' },
  quiet: { title: 'House rules, attic', text: 'We light nothing. We cook nothing. We talk with our hands.\n\nLast week Mara laughed out loud, and we lost the stove.\nIt was a very good joke.' },
  train: { title: 'Driver\'s log, train 417', text: '18:04. Stopped at a red signal.\n19:30. Still red. Everybody has got out and walked.\n02:15. It came along the line, lifted the last carriage and looked inside, like a man looking into his lunch box. Then it put us down again.' },
  desk: { title: 'Signal box, desk 3: A. Lind', text: 'Order to Unit 9: Bring back everything of value.\n\nDay 3: It has brought back 41 doors.\nDay 12: I told it to stop. It said: Not finished.\nDay 40: It has brought back the radio mast.\nUnit 9 no longer answers.' },
  boiler: { title: 'Boiler room', text: 'The steam is still on. I do not know who keeps the fire going, and I have stopped asking.\n\nThe tomatoes are doing very well.' },
  pods: { title: 'Please note', text: 'Do not touch the big pods. Do not stand near the big pods.\nIf they spit at you, hit it back. They hate fire.\n\nI am sorry about the begonias.\nThe gardener' },
  yard: { title: 'I looked through the gate', text: 'It is all in there, in rows: every door, every lamp, every piano. It has polished them.\n\nAt the far end stands a desk, with a chair and a pen.\nNobody is sitting at it.' },
} satisfies Record<string, Note>;
export type NoteId = keyof typeof NOTES;

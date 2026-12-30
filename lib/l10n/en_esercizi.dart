/// Gli esercizi di Falcata in inglese: nome, a cosa serve, come si fa.
///
/// Sono a parte dalle frasi di `tr()` perche' l'esercizio si riconosce
/// dal suo id, non dalla frase italiana: cosi' si puo' ritoccare il testo
/// italiano senza perdere l'inglese.
const Map<String, (String, String, String)> eserciziInglesi =
    <String, (String, String, String)>{
  'riscaldamento': (
    'Warm-up',
    '',
    '',
  ),
  'punte_tese': (
    'Straight-leg calf raises',
    'calves, Achilles tendon',
    'Standing, feet hip-width apart. Rise onto your toes in one second, hold for a moment, lower in two.',
  ),
  'punte_soleo': (
    'Bent-knee calf raises',
    'soleus: the calf muscle that carries your running',
    'Knees bent and still, as in a half squat. Rise onto your toes without straightening your legs: this works the soleus.',
  ),
  'punte_una_gamba': (
    'Single-leg calf raises on a step',
    'calf and ankle, one at a time',
    'One forefoot on the edge of the step, the other leg bent behind. Lower your heel below the step, then rise as high as you can.',
  ),
  'tenuta_punte': (
    'Calf raise hold',
    'Achilles tendon: load without impact',
    'Rise halfway onto your toes and hold still. Breathe, ankles straight, weight on the big toe.',
  ),
  'affondi_indietro': (
    'Reverse lunges',
    'thighs and glutes',
    'Take a long step back and lower until your back knee almost touches the floor. Push through your front heel to come back up.',
  ),
  'squat_bulgaro': (
    'Bulgarian split squat',
    'quads and glutes, the most effective one at home',
    'Top of your back foot on the chair, front foot well forward. Lower straight down, front knee stays over the ankle.',
  ),
  'step_down': (
    'Step-down from a step',
    'knee control on the way down',
    'Stand on one leg on the step. Lower slowly until the other heel brushes the floor: the knee does not cave inwards.',
  ),
  'step_up': (
    'Step-up with high knee',
    'drive and running posture',
    'One foot on the step. Push and step up, bringing the other knee up as in running. Step down with control.',
  ),
  'squat_una_gamba': (
    'Single-leg squat to a chair',
    'real strength on one leg',
    'Sit on the edge of the chair, one foot on the floor and the other forward. Stand up on one leg, then sit down slowly.',
  ),
  'ponte': (
    'Glute bridge',
    'glutes, stable pelvis',
    'Lying on your back, feet close to your bottom. Push through your heels until shoulders, hips and knees are in line. Lower slowly.',
  ),
  'ponte_una_gamba': (
    'Single-leg glute bridge',
    'glutes, one leg at a time',
    'Like the bridge, with one leg straight up. The pelvis stays level and does not drop on the side of the free leg.',
  ),
  'stacco_una_gamba': (
    'Single-leg deadlift',
    'hamstrings, glutes, balance',
    'On one leg, knee slightly bent. Torso forward and free leg back, in line, until both are almost horizontal.',
  ),
  'curl_asciugamano': (
    'Towel hamstring curls',
    'hamstrings: the heels slide',
    'Hips up as in the bridge, heels on a towel. Straighten your legs sliding it away, then pull it back towards you.',
  ),
  'buongiorno': (
    'Good mornings',
    'back and hamstrings, hinge at the hips',
    'Hands behind your head, knees soft. Bend forward from the hips with a straight back, then come up driving the hips forward.',
  ),
  'plank_laterale': (
    'Side plank',
    'hips: the pelvis does not sag',
    'On your side, elbow under the shoulder. Lift your hips until your body is a straight line, and hold.',
  ),
  'plank_laterale_gamba': (
    'Side plank with leg lift',
    'gluteus medius: the knee stays aligned',
    'From the side plank lift the top leg, foot flexed, and lower it without letting the hips drop.',
  ),
  'copenhagen': (
    'Copenhagen plank',
    'inner thigh and groin',
    'Side plank with the top leg resting on the chair. Bring the bottom leg up until it touches the chair.',
  ),
  'affondo_laterale': (
    'Side lunge',
    'adductors and glutes, sideways',
    'Feet wide. Sit to one side bending that knee, the other leg stays straight. Push and come back to the centre.',
  ),
  'conchiglia': (
    'Clamshell',
    'gluteus medius, slow and controlled',
    'On your side, knees bent and feet together. Open the top knee like a clamshell, without rotating your pelvis.',
  ),
  'wall_sit': (
    'Wall sit',
    'quads and patellar tendon',
    'Back against the wall, lower until your thighs are parallel to the floor. Knees over ankles, and hold still.',
  ),
  'tenuta_affondo': (
    'Lunge hold',
    'thighs and glutes, still at the bottom',
    'Lower into a lunge and stop at the bottom: front knee over the ankle, torso upright. Breathe.',
  ),
  'reverse_nordic': (
    'Easy reverse Nordic',
    'quads under stretch',
    'Kneeling, torso upright. Lean back in a line from knees to head, only as far as you can control. Come back up.',
  ),
  'pogo': (
    'Pogo hops',
    'the spring in your foot: short bounces',
    'Small, quick hops on your toes, knees almost straight. The foot bounces like a spring: little time on the ground.',
  ),
  'skip': (
    'High knees',
    'high knees, quick feet',
    'Run on the spot with high knees and arms following. Short contacts, on the forefoot.',
  ),
  'saltelli_una_gamba': (
    'Single-leg hops',
    'reactive ankle and knee',
    'On one leg, small controlled hops. Land softly, knee over the foot.',
  ),
  'balzi': (
    'Alternating bounds',
    'long, springy stride',
    'Run in long bounds: push hard with one leg and land on the other, with the front knee high.',
  ),
  'atterraggio': (
    'Step landing',
    'soft landings: knees over feet',
    'Hop down from the step and land on both feet in a half squat, soft and still. Step back up and repeat.',
  ),
  'plank': (
    'Plank',
    'core: the torso does not collapse',
    'On your forearms and toes. Body in line from head to heels, belly in. Hold still.',
  ),
  'dead_bug': (
    'Dead bug',
    'deep core, back on the floor',
    'Back on the floor, arms up, knees over hips. Reach out one arm and the opposite leg, your back stays down.',
  ),
  'bird_dog': (
    'Bird dog',
    'stable back, opposite arm and leg',
    'On all fours. Reach one arm forward and the opposite leg back, in line. Hold for two seconds, then switch.',
  ),
  'scalatore': (
    'Mountain climbers',
    'core and rhythm, knees to chest',
    'Plank on your hands. Bring one knee towards your chest and then the other, rhythmically, without lifting your hips.',
  ),
};

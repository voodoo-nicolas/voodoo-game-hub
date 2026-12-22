/** Difficulty d 1..10 -> bank tier: 0 easy (1-3), 1 medium (4-7), 2 hard (8-10). */
export const tierOf = (d: number) => (d <= 3 ? 0 : d <= 7 ? 1 : 2);

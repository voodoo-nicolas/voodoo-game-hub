// The tests run on FakeDb; nothing may reach a real database.
export function createClient() { throw new Error("no database in tests"); }

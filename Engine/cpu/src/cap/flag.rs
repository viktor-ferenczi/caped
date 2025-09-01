#[repr(u16)]
#[derive(Clone, Copy, Debug, Eq, PartialEq, Hash)]
pub enum Flag {
    Invert = 1 << 0,
    Wrap = 1 << 1,
    Single = 1 << 2,
    Pad = 1 << 3,
    Crop = 1 << 4,
    Repeat = 1 << 5,
    RuleType = 1 << 6,
    GroupType = 1 << 7,
    RecordMatch = 1 << 8,
    RecordChange = 1 << 9,
}




# Within scope: 
- Simple Structs
- Structs that depend on other structs
- Impl's attached for structs and labeled with #[shadow_controller] or something similar 


# Out of scope:
- Anything with generics... We assume they're useless lol 
- No "where" clauses allowed (because they're used for generics only)

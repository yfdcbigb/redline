package charterdao

// foundingMembers are the members when the realm is deployed. After that
// the list changes only through passed AddMember / RemoveMember proposals.
//
// PLACEHOLDERS: these are the `gno test` addresses
// testutils.TestAddress("alice"), ("bob") and ("carol"). Replace them with
// the real founding members' addresses before deploying (sprint step G2);
// the tests refer to the members by these names.
var foundingMembers = []address{
	"g1v9kxjcm9ta047h6lta047h6lta047h6lzd40gh", // PLACEHOLDER alice
	"g1vfhkyh6lta047h6lta047h6lta047h6l03vdhu", // PLACEHOLDER bob
	"g1vdshymmvta047h6lta047h6lta047h6l2asz94", // PLACEHOLDER carol
}

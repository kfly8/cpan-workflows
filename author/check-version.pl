use v5.36;

# Checks the version of the module in the current directory, whose file is given by .tagpr:
#   perl check-version.pl         # the same in META.json, and not older than the previous ones
#   perl check-version.pl v1.2.3  # and the one of this tag
#
# For CPAN, 0.10 is v0.100.0: v0.11.0 would be older than it, and never be indexed.

use CPAN::Meta;
use Module::Metadata;
use version;

my ($tag) = @ARGV;

chomp(my $file = `git config --file .tagpr tagpr.versionFile`);
die "No tagpr.versionFile in .tagpr\n" unless length $file;

my $version = Module::Metadata->new_from_file($file)->version // die "No version in $file\n";
my $meta    = CPAN::Meta->load_file('META.json')->version;
die "The version is $version in $file, and $meta in META.json\n" unless "$version" eq $meta;
die "The version is $version in $file, but the tag is $tag\n" if defined $tag && "$version" ne $tag;

my @tags = grep { /\Av?[0-9]+(?:\.[0-9]+)*\z/ } split /\n/, `git tag --list`;
my ($latest) = sort { version->parse($b) <=> version->parse($a) } @tags;
die "$version is older than $latest\n" if defined $latest && version->parse($version) < version->parse($latest);

say "$version, after ", $latest // 'nothing';

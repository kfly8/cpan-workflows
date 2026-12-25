use v5.36;

# Locks what a cpanfile installs, dependencies included. Requires Carton. Usage:
#   perl author/lock.pl minilla
#
# Writes 02packages.details.txt next to the cpanfile: the same format as the index of CPAN, reduced to
# the modules we need. This is what the CI gives to cpm. Use the same minor version of Perl as the
# workflow: the modules of its core are not in there.

use Carton::Snapshot;
use File::Copy qw(copy);
use File::Spec::Functions qw(rel2abs);
use File::Temp qw(tempdir);

my $directory = rel2abs(shift // die "Usage: $0 directory\n");
my $temporary = tempdir(CLEANUP => 1);

copy("$directory/cpanfile", "$temporary/cpanfile") or die "$directory/cpanfile: $!\n";
chdir $temporary or die "$temporary: $!\n";
system('carton', 'install') == 0 or die "carton failed\n";

my $snapshot = Carton::Snapshot->new(path => "$temporary/cpanfile.snapshot");
$snapshot->load;

open my $fh, '>', "$directory/02packages.details.txt" or die "$directory: $!\n";
$snapshot->index->write($fh);
close $fh or die "$directory: $!\n";

chdir $directory;    # to let the temporary one be deleted

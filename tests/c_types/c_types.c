const int size_of_double = sizeof(double);
const int size_of_long_double = sizeof(long double);

double half(double x) { return x / 2; }

/* Only what an object of the type holds: not every runtime computes with it */
long double same(int before, long double x, int after)
{
    return before == 1 && after == 2 ? x : 0;
}

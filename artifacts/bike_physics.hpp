#pragma once
#include <algorithm>
#include <cmath>
#include <cstddef>
#include <vector>

// Track resampled by ARC LENGTH: sinSlope[i] = dz/ds at s = i*ds
struct Track {
    double ds = 1.0;
    bool loop = false;            // loop: do not repeat the first sample at the end
    std::vector<double> sinSlope; // needs at least 2 samples

    double length() const { return ds * (sinSlope.size() - (loop ? 0 : 1)); }

    double slope(double s) const {
        const std::size_t n = sinSlope.size();
        if (loop) { s = std::fmod(s, length()); if (s < 0) s += length(); }
        else      { s = std::clamp(s, 0.0, length()); }
        const double u = s / ds;
        std::size_t i = static_cast<std::size_t>(u);
        const double f = u - i;
        std::size_t j = i + 1;
        if (loop) { i %= n; j %= n; }
        else      { i = std::min(i, n - 1); j = std::min(j, n - 1); }
        return sinSlope[i] + f * (sinSlope[j] - sinSlope[i]);
    }
};

struct Params {
    double m = 87.61159, cRoll = 0.0025, cdA = 0.3086613;
    double g = 9.81, rho = 1.225;
    double maxDrive = 300.0;      // N, limits P/v near standstill
};

struct State { double s = 0, v = 0; }; // total distance (m), speed (m/s)

inline double accel(const Track& t, const Params& p, double s, double v,
                    double power, double brake) {
    v = std::max(v, 0.0);
    const double sa = t.slope(s);
    const double ca = std::sqrt(std::max(0.0, 1.0 - sa * sa));
    const double drive = power > 0 ? std::min(p.maxDrive, power / std::max(v, 0.01)) : 0.0;
    const double drag = 0.5 * p.rho * p.cdA * v * v;
    return (drive - drag - brake) / p.m - p.g * (sa + p.cRoll * ca);
}

// One RK4 step. brake is a force in N (>= 0). The rider never rolls backwards.
inline void step(const Track& t, const Params& p, State& x,
                 double power, double brake, double h) {
    auto a = [&](double s, double v) { return accel(t, p, s, v, power, brake); };
    const double v1 = x.v,                       a1 = a(x.s, v1);
    const double v2 = std::max(0.0, x.v + h/2*a1), a2 = a(x.s + h/2*v1, v2);
    const double v3 = std::max(0.0, x.v + h/2*a2), a3 = a(x.s + h/2*v2, v3);
    const double v4 = std::max(0.0, x.v + h*a3),   a4 = a(x.s + h*v3, v4);
    x.s += h/6 * (v1 + 2*v2 + 2*v3 + v4);
    x.v = std::max(0.0, x.v + h/6 * (a1 + 2*a2 + 2*a3 + a4));
}

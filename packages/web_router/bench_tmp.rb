import web_router as R
import time

to make_encoded(copies)
    set encoded to "%41x"
    set index to 0
    while index < copies
        set encoded to encoded + encoded
        set index to index + 1
    end
    give back encoded
end

to measure(encoded)
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/f/:v", "f")
    set best to 1000000000
    set runs to 0
    while runs < 3
        set started to time.now()
        set decoded to R.match_route(router, "GET", "/f/" + encoded)
        set finished to time.now()
        set elapsed to (finished.seconds - started.seconds) + (finished.nanoseconds - started.nanoseconds) / 1000000000
        if elapsed < best then
            set best to elapsed
        end
        set runs to runs + 1
    end
    give back best
end

set small to make_encoded(10)
set large to make_encoded(13)
print("small bytes " + to_text(length(small)))
print("large bytes " + to_text(length(large)))
set small_secs to measure(small)
set large_secs to measure(large)
print("small secs " + to_text(small_secs))
print("large secs " + to_text(large_secs))
print("ratio " + to_text(large_secs / small_secs))

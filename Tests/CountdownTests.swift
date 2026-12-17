import Foundation

@main
struct CountdownTests {
    static func main() {
        var clock = Countdown()
        let start = ContinuousClock.now
        precondition(clock.idle && clock.text == "25:00")
        clock.reset(to: 1)
        clock.toggle(at: start)
        clock.tick(at: start + .milliseconds(1300))
        precondition(clock.text == "00:59" && clock.running)
        clock.toggle(at: start + .milliseconds(1600))
        clock.tick(at: start + .seconds(90))
        precondition(!clock.running && !clock.idle && clock.seconds == 59)
        clock.toggle(at: start + .seconds(100))
        clock.tick(at: start + .milliseconds(158399))
        precondition(clock.seconds == 1)
        clock.tick(at: start + .milliseconds(158400))
        precondition(clock.finished && !clock.running && clock.text == "00:00")
        clock.toggle(at: start + .seconds(170))
        precondition(clock.seconds == 60 && clock.running)
        clock.tick(at: start + .seconds(1000))
        precondition(clock.finished && clock.progress == 0)
        clock.reset(to: 250)
        precondition(clock.text == "99:00")
        clock.reset(to: 0)
        precondition(clock.text == "01:00" && clock.idle)
        print("Countdown tests passed")
    }
}

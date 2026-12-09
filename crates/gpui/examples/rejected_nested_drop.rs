//! Native review fixture. Use identical source with the baseline and candidate GPUI revisions.

#[path = "example_support/fonts.rs"]
mod example_support;

use gpui::{
    App, Bounds, Context, FocusHandle, KeyDownEvent, MouseButton, SharedString, TitlebarOptions,
    Window, WindowBounds, WindowOptions, div, prelude::*, px, rgb, size,
};
use gpui_platform::application;

#[derive(Clone, Copy, PartialEq, Eq)]
enum Scenario {
    ParentFallback,
    ChildAccepts,
    BothReject,
    DifferentPayload,
}

impl Scenario {
    const ALL: [Self; 4] = [
        Self::ParentFallback,
        Self::ChildAccepts,
        Self::BothReject,
        Self::DifferentPayload,
    ];

    fn label(self) -> &'static str {
        match self {
            Self::ParentFallback => "1  Child rejects",
            Self::ChildAccepts => "2  Child accepts",
            Self::BothReject => "3  Both reject",
            Self::DifferentPayload => "4  Other payload",
        }
    }

    fn expectation(self) -> &'static str {
        match self {
            Self::ParentFallback => "Expected: releasing over the child calls the parent once.",
            Self::ChildAccepts => "Expected: releasing over the child calls only the child once.",
            Self::BothReject => "Expected: neither handler runs; release ends the drag.",
            Self::DifferentPayload => {
                "Expected: the child handles String only; u32 reaches the parent."
            }
        }
    }
}

struct DragPreview;

impl Render for DragPreview {
    fn render(&mut self, _: &mut Window, _: &mut Context<Self>) -> impl IntoElement {
        div()
            .px_3()
            .py_2()
            .rounded_md()
            .bg(rgb(0x1d4ed8))
            .text_color(rgb(0xffffff))
            .child("Payload 17")
    }
}

struct Review {
    build_label: SharedString,
    focus: FocusHandle,
    scenario: Scenario,
    started: usize,
    parent_drops: usize,
    child_drops: usize,
    awaiting_release: bool,
    status: SharedString,
}

impl Review {
    fn reset(&mut self, window: &mut Window, cx: &mut Context<Self>) {
        cx.stop_active_drag(window);
        self.started = 0;
        self.parent_drops = 0;
        self.child_drops = 0;
        self.awaiting_release = false;
        self.status = "Ready. Drag the blue source into the inner child.".into();
        cx.notify();
    }

    fn select(&mut self, scenario: Scenario, window: &mut Window, cx: &mut Context<Self>) {
        self.scenario = scenario;
        self.reset(window, cx);
    }

    fn receive(&mut self, parent: bool, value: u32, cx: &mut Context<Self>) {
        let recipient = if parent {
            self.parent_drops += 1;
            "Parent"
        } else {
            self.child_drops += 1;
            "Child"
        };
        self.awaiting_release = false;
        self.status = format!("{recipient} received payload {value}.").into();
        println!(
            "{} | {} | {recipient} received {value}; started={}, parent={}, child={}",
            self.build_label,
            self.scenario.label(),
            self.started,
            self.parent_drops,
            self.child_drops
        );
        cx.notify();
    }

    fn key_down(&mut self, event: &KeyDownEvent, window: &mut Window, cx: &mut Context<Self>) {
        match event.keystroke.key.as_str() {
            "1" => self.select(Scenario::ParentFallback, window, cx),
            "2" => self.select(Scenario::ChildAccepts, window, cx),
            "3" => self.select(Scenario::BothReject, window, cx),
            "4" => self.select(Scenario::DifferentPayload, window, cx),
            "r" => self.reset(window, cx),
            "escape" => {
                // Escape cancellation belongs to this example, not an automatic GPUI binding.
                if cx.stop_active_drag(window) {
                    self.awaiting_release = false;
                    self.status =
                        "Cancelled by the example's Escape handler. No drop delivered.".into();
                    cx.notify();
                }
            }
            _ => return,
        }
        cx.stop_propagation();
    }
}

impl Render for Review {
    fn render(&mut self, _: &mut Window, cx: &mut Context<Self>) -> impl IntoElement {
        let scenario = self.scenario;
        let source_owner = cx.entity().downgrade();
        let child = div()
            .id("child")
            .flex()
            .flex_col()
            .items_center()
            .justify_center()
            .gap_2()
            .w_full()
            .h(px(100.))
            .border_2()
            .border_color(rgb(0xc2410c))
            .rounded_md()
            .bg(rgb(0xffedd5))
            .text_color(rgb(0x7c2d12))
            .child("CHILD — release here")
            .child(match scenario {
                Scenario::ChildAccepts => "Accepts u32",
                Scenario::DifferentPayload => "Handles String only",
                _ => "Rejects u32",
            })
            .can_drop(move |_, _, _| {
                matches!(
                    scenario,
                    Scenario::ChildAccepts | Scenario::DifferentPayload
                )
            })
            .when(scenario != Scenario::DifferentPayload, |this| {
                this.on_drop(cx.listener(|this, value: &u32, _, cx| {
                    this.receive(false, *value, cx);
                }))
            })
            .when(scenario == Scenario::DifferentPayload, |this| {
                this.on_drop(cx.listener(|this, value: &String, _, cx| {
                    this.child_drops += 1;
                    this.awaiting_release = false;
                    this.status = format!("Unexpected String drop: {value}").into();
                    cx.notify();
                }))
            });

        div()
            .id("review")
            .track_focus(&self.focus)
            .on_key_down(cx.listener(Self::key_down))
            .on_mouse_down(
                MouseButton::Left,
                cx.listener(|this, _, window, cx| {
                    window.focus(&this.focus, cx);
                }),
            )
            .on_mouse_up(
                MouseButton::Left,
                cx.listener(|this, _, _, cx| {
                    if this.awaiting_release {
                        this.awaiting_release = false;
                        this.status = "Released with no drop handler called.".into();
                        cx.notify();
                    }
                }),
            )
            .size_full()
            .p_4()
            .flex()
            .flex_col()
            .gap_2()
            .bg(rgb(0xf8fafc))
            .text_color(rgb(0x0f172a))
            .text_size(px(14.))
            .line_height(px(20.))
            .child(
                div()
                    .text_xl()
                    .line_height(px(28.))
                    .child("GPUI · Nested drop review"),
            )
            .child(self.build_label.clone())
            .child(div().flex().flex_wrap().gap_2().children(
                Scenario::ALL.into_iter().enumerate().map(|(index, item)| {
                    div()
                        .id(("scenario", index))
                        .px_3()
                        .py_2()
                        .rounded_md()
                        .border_1()
                        .border_color(rgb(0x64748b))
                        .bg(if scenario == item {
                            rgb(0xdbeafe)
                        } else {
                            rgb(0xffffff)
                        })
                        .cursor_pointer()
                        .child(item.label())
                        .on_click(cx.listener(move |this, _, window, cx| {
                            this.select(item, window, cx);
                        }))
                }),
            ))
            .child(scenario.expectation())
            .child(
                div()
                    .flex()
                    .gap_5()
                    .items_start()
                    .child(
                        div()
                            .id("source")
                            .w(px(180.))
                            .h(px(96.))
                            .flex()
                            .items_center()
                            .justify_center()
                            .rounded_md()
                            .bg(rgb(0x1d4ed8))
                            .text_color(rgb(0xffffff))
                            .cursor_move()
                            .child("Drag payload 17")
                            .on_drag(17_u32, move |_, _, _, cx| {
                                source_owner
                                    .update(cx, |this, cx| {
                                        this.started += 1;
                                        this.awaiting_release = true;
                                        this.status =
                                            "Dragging. Release over a target or press Escape."
                                                .into();
                                        cx.notify();
                                    })
                                    .ok();
                                cx.new(|_| DragPreview)
                            }),
                    )
                    .child(
                        div()
                            .id("parent")
                            .flex_1()
                            .min_w_0()
                            .p_3()
                            .flex()
                            .flex_col()
                            .gap_2()
                            .border_2()
                            .border_color(rgb(0x15803d))
                            .rounded_md()
                            .bg(rgb(0xdcfce7))
                            .text_color(rgb(0x14532d))
                            .can_drop(move |_, _, _| scenario != Scenario::BothReject)
                            .on_drop(cx.listener(|this, value: &u32, _, cx| {
                                this.receive(true, *value, cx);
                            }))
                            .child(if scenario == Scenario::BothReject {
                                "PARENT — rejects u32"
                            } else {
                                "PARENT — accepts u32"
                            })
                            .child(child)
                            .child("Exposed green area: drop directly on the parent."),
                    ),
            )
            .child(div().p_3().rounded_md().bg(rgb(0xe2e8f0)).child(format!(
                "Started: {}    Parent: {}    Child: {}    Active drag: {}",
                self.started,
                self.parent_drops,
                self.child_drops,
                if cx.has_active_drag() { "yes" } else { "no" }
            )))
            .child(self.status.clone())
            .child(
                "Outside both boxes: release without delivery. Keys 1–4 select a case; R resets.",
            )
            .child("Hold a drag, then Escape: this example explicitly cancels it.")
    }
}

fn main() {
    let build_label: SharedString = std::env::args()
        .nth(1)
        .unwrap_or_else(|| "Build revision not supplied".into())
        .into();
    application().run(move |cx: &mut App| {
        if !example_support::load_fonts(cx) {
            return;
        }
        cx.on_window_closed(|cx, _| {
            if cx.windows().is_empty() {
                cx.quit();
            }
        })
        .detach();
        let bounds = Bounds::centered(None, size(px(880.), px(620.)), cx);
        cx.open_window(
            WindowOptions {
                window_bounds: Some(WindowBounds::Windowed(bounds)),
                window_min_size: Some(size(px(760.), px(600.))),
                titlebar: Some(TitlebarOptions {
                    title: Some(format!("GPUI Nested Drop — {build_label}").into()),
                    ..Default::default()
                }),
                ..Default::default()
            },
            |window, cx| {
                cx.new(|cx| {
                    let focus = cx.focus_handle();
                    window.focus(&focus, cx);
                    Review {
                        build_label,
                        focus,
                        scenario: Scenario::ParentFallback,
                        started: 0,
                        parent_drops: 0,
                        child_drops: 0,
                        awaiting_release: false,
                        status: "Ready. Drag the blue source into the inner child.".into(),
                    }
                })
            },
        )
        .detach_and_log_err(cx);
        cx.activate(true);
    });
}

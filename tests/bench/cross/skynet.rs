// Work-stealing async task tree peer for skynet (2 rounds x 1000 leaves, div=10).
use std::collections::VecDeque;
use std::sync::atomic::{AtomicI64, AtomicUsize, Ordering};
use std::sync::{Arc, Condvar, Mutex};
use std::thread;

const NO_PARENT: usize = usize::MAX;

struct Node {
    parent: AtomicUsize,
    remaining: AtomicUsize,
    sum: AtomicI64,
}

#[derive(Clone, Copy)]
struct Task {
    num: i64,
    size: i64,
    parent: usize,
}

struct Pool {
    queue: Mutex<(VecDeque<Task>, bool)>,
    cv: Condvar,
    done_mu: Mutex<bool>,
    done_cv: Condvar,
}

fn complete_node(nodes: &[Node], mut idx: usize, mut val: i64, pool: &Pool) {
    loop {
        let node = &nodes[idx];
        node.sum.fetch_add(val, Ordering::Relaxed);
        if node.remaining.fetch_sub(1, Ordering::AcqRel) != 1 {
            return;
        }
        val = node.sum.load(Ordering::Acquire);
        let par = node.parent.load(Ordering::Acquire);
        if par == NO_PARENT {
            let mut done = pool.done_mu.lock().unwrap();
            *done = true;
            pool.done_cv.notify_one();
            return;
        }
        idx = par;
    }
}

fn run_skynet(size: i64, div: i64, workers: usize) -> i64 {
    let max_nodes = ((size - 1) / (div - 1)) as usize + 2;
    let mut nodes_vec = Vec::with_capacity(max_nodes);
    for _ in 0..max_nodes {
        nodes_vec.push(Node {
            parent: AtomicUsize::new(NO_PARENT),
            remaining: AtomicUsize::new(0),
            sum: AtomicI64::new(0),
        });
    }
    nodes_vec[0].remaining.store(1, Ordering::Relaxed);
    let nodes = Arc::new(nodes_vec);
    let next_node = Arc::new(AtomicUsize::new(1));

    let pool = Arc::new(Pool {
        queue: Mutex::new((VecDeque::with_capacity(256), false)),
        cv: Condvar::new(),
        done_mu: Mutex::new(false),
        done_cv: Condvar::new(),
    });
    {
        let mut q = pool.queue.lock().unwrap();
        q.0.push_back(Task {
            num: 0,
            size,
            parent: 0,
        });
    }

    thread::scope(|s| {
        for _ in 0..workers {
            let pool = Arc::clone(&pool);
            let nodes = Arc::clone(&nodes);
            let next_node = Arc::clone(&next_node);
            s.spawn(move || {
                let mut local: Vec<Task> = Vec::with_capacity(32);
                loop {
                    let task = if let Some(t) = local.pop() {
                        t
                    } else {
                        let mut q = pool.queue.lock().unwrap();
                        loop {
                            if let Some(t) = q.0.pop_front() {
                                break t;
                            }
                            if q.1 {
                                return;
                            }
                            q = pool.cv.wait(q).unwrap();
                        }
                    };

                    if task.size == 1 {
                        complete_node(&nodes, task.parent, task.num, &pool);
                    } else {
                        let sub = task.size / div;
                        let my_idx = next_node.fetch_add(1, Ordering::Relaxed);
                        nodes[my_idx].parent.store(task.parent, Ordering::Relaxed);
                        nodes[my_idx].sum.store(0, Ordering::Relaxed);
                        nodes[my_idx].remaining.store(div as usize, Ordering::Release);

                        let mut q = pool.queue.lock().unwrap();
                        for i in 0..(div - 1) {
                            q.0.push_back(Task {
                                num: task.num + i * sub,
                                size: sub,
                                parent: my_idx,
                            });
                        }
                        drop(q);
                        pool.cv.notify_all();
                        local.push(Task {
                            num: task.num + (div - 1) * sub,
                            size: sub,
                            parent: my_idx,
                        });
                    }
                }
            });
        }

        let mut done = pool.done_mu.lock().unwrap();
        while !*done {
            done = pool.done_cv.wait(done).unwrap();
        }
        drop(done);
        let mut q = pool.queue.lock().unwrap();
        q.1 = true;
        drop(q);
        pool.cv.notify_all();
    });

    nodes[0].sum.load(Ordering::Acquire)
}

fn main() {
    let workers = thread::available_parallelism()
        .map(|n| n.get())
        .unwrap_or(8)
        .min(16);
    let mut total: i64 = 0;
    for _ in 0..2 {
        total += run_skynet(1000, 10, workers);
    }
    println!("{}", total);
}
